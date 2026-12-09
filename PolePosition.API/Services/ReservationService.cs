using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;

namespace PolePosition.API.Services;

public interface IReservationService
{
    Task<PagedResult<ReservationDto>> GetAsync(ReservationSearchQuery query, string userId, bool isAdmin);
    Task<ReservationDto> GetByIdAsync(int id, string userId, bool isAdmin);
    Task<ReservationDto> CreateAsync(ReservationCreateDto dto, string userId, bool isAdmin);
    Task<ReservationDto> ApproveAsync(int id, string adminId);
    Task<ReservationDto> RejectAsync(int id, ReservationRejectDto dto, string adminId);
    Task<ReservationDto> CancelAsync(int id, string userId, bool isAdmin);
}

public class ReservationService : IReservationService
{
    private static readonly TimeSpan CancellationDeadline = TimeSpan.FromHours(24);

    private readonly ApplicationDbContext _context;
    private readonly IPaymentService _payments;

    public ReservationService(ApplicationDbContext context, IPaymentService payments)
    {
        _context = context;
        _payments = payments;
    }

    public async Task<PagedResult<ReservationDto>> GetAsync(ReservationSearchQuery query, string userId, bool isAdmin)
    {
        var reservations = _context.Reservations.AsNoTracking().AsQueryable();

        if (!isAdmin)
            reservations = reservations.Where(r => r.DriverId == userId);
        else if (!string.IsNullOrWhiteSpace(query.DriverId))
            reservations = reservations.Where(r => r.DriverId == query.DriverId);

        if (query.Status.HasValue)
            reservations = reservations.Where(r => r.Status == query.Status.Value);

        if (query.SessionTypeId.HasValue)
            reservations = reservations.Where(r => r.Session!.SessionTypeId == query.SessionTypeId.Value);

        if (query.SessionId.HasValue)
            reservations = reservations.Where(r => r.SessionId == query.SessionId.Value);

        if (query.From.HasValue)
            reservations = reservations.Where(r => r.Session!.StartTime >= query.From.Value);

        if (query.To.HasValue)
            reservations = reservations.Where(r => r.Session!.StartTime <= query.To.Value);

        if (isAdmin && !string.IsNullOrWhiteSpace(query.Search))
        {
            var search = query.Search.Trim();
            reservations = reservations.Where(r =>
                r.Driver!.FirstName.Contains(search) ||
                r.Driver.LastName.Contains(search) ||
                r.Driver.Email!.Contains(search));
        }

        var totalCount = await reservations.CountAsync();

        var items = await Project(reservations
                .OrderByDescending(r => r.CreatedAt)
                .Skip((query.Page - 1) * query.PageSize)
                .Take(query.PageSize))
            .ToListAsync();

        return new PagedResult<ReservationDto>
        {
            Items = items,
            TotalCount = totalCount,
            Page = query.Page,
            PageSize = query.PageSize
        };
    }

    public async Task<ReservationDto> GetByIdAsync(int id, string userId, bool isAdmin)
    {
        var reservation = await Project(_context.Reservations.AsNoTracking().Where(r => r.Id == id))
            .FirstOrDefaultAsync();

        if (reservation == null || (!isAdmin && reservation.DriverId != userId))
            throw new NotFoundException("Rezervacija nije pronađena.");

        return reservation;
    }

    public async Task<ReservationDto> CreateAsync(ReservationCreateDto dto, string userId, bool isAdmin)
    {
        string driverId = userId;

        if (isAdmin)
        {
            if (string.IsNullOrWhiteSpace(dto.DriverId))
                throw new BusinessException("Odaberite vozača za kojeg se pravi rezervacija.");

            if (!await _context.Users.AnyAsync(u => u.Id == dto.DriverId))
                throw new BusinessException("Odabrani vozač ne postoji.");

            driverId = dto.DriverId;
        }

        var session = await _context.Sessions.AsNoTracking().FirstOrDefaultAsync(s => s.Id == dto.SessionId)
            ?? throw new BusinessException("Odabrani termin ne postoji.");

        if (session.Status != SessionStatus.Confirmed)
            throw new BusinessException("Termin nije dostupan za rezervaciju.");

        if (session.StartTime <= DateTime.UtcNow)
            throw new BusinessException("Termin je već počeo.");

        var alreadyBooked = await _context.Reservations.AnyAsync(r =>
            r.SessionId == session.Id && r.Status != ReservationStatus.Cancelled);

        if (alreadyBooked)
            throw new BusinessException("Termin je već rezervisan.");

        var driverBusy = await _context.Reservations.AnyAsync(r =>
            r.DriverId == driverId &&
            r.Status != ReservationStatus.Cancelled &&
            r.Session!.StartTime < session.EndTime && r.Session.EndTime > session.StartTime);

        if (driverBusy)
            throw new BusinessException("Vozač već ima rezervaciju u preklapajućem terminu.");

        var equipmentIds = dto.EquipmentTypeIds.Distinct().ToList();
        var equipment = await _context.EquipmentTypes.AsNoTracking()
            .Where(e => equipmentIds.Contains(e.Id))
            .ToListAsync();

        if (equipment.Count != equipmentIds.Count)
            throw new BusinessException("Odabrana oprema ne postoji.");

        var reservation = new Reservation
        {
            DriverId = driverId,
            SessionId = session.Id,
            TotalPrice = session.Price + equipment.Sum(e => e.AdditionalPrice),
            Status = isAdmin ? ReservationStatus.Confirmed : ReservationStatus.Pending,
            ReservationEquipments = equipment
                .Select(e => new ReservationEquipment { EquipmentTypeId = e.Id })
                .ToList()
        };

        if (isAdmin)
        {
            reservation.ReviewedByUserId = userId;
            reservation.ReviewedAt = DateTime.UtcNow;
            AddNotification(driverId, "Rezervacija potvrđena",
                $"Rezervisan je termin {session.StartTime:dd.MM.yyyy HH:mm} (UTC). Možete izvršiti plaćanje.");
        }

        _context.Reservations.Add(reservation);

        try
        {
            await _context.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            throw new BusinessException("Termin je upravo rezervisan. Odaberite drugi termin.");
        }

        return await GetByIdAsync(reservation.Id, userId, isAdmin);
    }

    public async Task<ReservationDto> ApproveAsync(int id, string adminId)
    {
        var reservation = await _context.Reservations.Include(r => r.Session)
            .FirstOrDefaultAsync(r => r.Id == id)
            ?? throw new NotFoundException("Rezervacija nije pronađena.");

        StateMachines.Reservation.EnsureTransition(reservation.Status, ReservationStatus.Confirmed, "Rezervacija");

        if (reservation.Session!.StartTime <= DateTime.UtcNow)
            throw new BusinessException("Termin je već počeo.");

        reservation.Status = ReservationStatus.Confirmed;
        reservation.ReviewedByUserId = adminId;
        reservation.ReviewedAt = DateTime.UtcNow;

        AddNotification(reservation.DriverId, "Rezervacija potvrđena",
            $"Vaša rezervacija za {reservation.Session.StartTime:dd.MM.yyyy HH:mm} (UTC) je potvrđena. Možete izvršiti plaćanje.");

        await _context.SaveChangesAsync();
        return await GetByIdAsync(id, adminId, true);
    }

    public async Task<ReservationDto> RejectAsync(int id, ReservationRejectDto dto, string adminId)
    {
        var reservation = await _context.Reservations.Include(r => r.Session)
            .FirstOrDefaultAsync(r => r.Id == id)
            ?? throw new NotFoundException("Rezervacija nije pronađena.");

        if (reservation.Status != ReservationStatus.Pending)
            throw new BusinessException("Samo rezervaciju na čekanju je moguće odbiti.");

        StateMachines.Reservation.EnsureTransition(reservation.Status, ReservationStatus.Cancelled, "Rezervacija");

        reservation.Status = ReservationStatus.Cancelled;
        reservation.ReviewedByUserId = adminId;
        reservation.ReviewedAt = DateTime.UtcNow;
        reservation.RejectionReason = dto.Reason.Trim();

        AddNotification(reservation.DriverId, "Rezervacija odbijena",
            $"Vaša rezervacija za {reservation.Session!.StartTime:dd.MM.yyyy HH:mm} (UTC) je odbijena. Razlog: {reservation.RejectionReason}");

        await _context.SaveChangesAsync();
        return await GetByIdAsync(id, adminId, true);
    }

    public async Task<ReservationDto> CancelAsync(int id, string userId, bool isAdmin)
    {
        var reservation = await _context.Reservations.Include(r => r.Session)
            .FirstOrDefaultAsync(r => r.Id == id)
            ?? throw new NotFoundException("Rezervacija nije pronađena.");

        if (!isAdmin && reservation.DriverId != userId)
            throw new NotFoundException("Rezervacija nije pronađena.");

        StateMachines.Reservation.EnsureTransition(reservation.Status, ReservationStatus.Cancelled, "Rezervacija");

        var timeLeft = reservation.Session!.StartTime - DateTime.UtcNow;

        if (timeLeft <= TimeSpan.Zero)
            throw new BusinessException("Termin je već počeo.");

        if (!isAdmin && timeLeft < CancellationDeadline)
            throw new BusinessException("Otkazivanje je moguće najkasnije 24 sata prije početka termina.");

        reservation.Status = ReservationStatus.Cancelled;

        var refunded = await _payments.RefundIfPaidAsync(reservation.Id);

        if (refunded.HasValue)
        {
            AddNotification(reservation.DriverId, "Rezervacija otkazana, povrat sredstava",
                $"Rezervacija za {reservation.Session.StartTime:dd.MM.yyyy HH:mm} (UTC) je otkazana. Povrat od {refunded.Value:0.00} je pokrenut.");
        }
        else if (isAdmin && reservation.DriverId != userId)
        {
            AddNotification(reservation.DriverId, "Rezervacija otkazana",
                $"Vaša rezervacija za {reservation.Session.StartTime:dd.MM.yyyy HH:mm} (UTC) je otkazana.");
        }

        await _context.SaveChangesAsync();
        return await GetByIdAsync(id, userId, isAdmin);
    }

    private void AddNotification(string userId, string title, string text)
    {
        _context.Notifications.Add(new Notification
        {
            UserId = userId,
            Title = title,
            Text = text
        });
    }

    private IQueryable<ReservationDto> Project(IQueryable<Reservation> reservations)
    {
        return reservations.Select(r => new ReservationDto
        {
            Id = r.Id,
            DriverId = r.DriverId,
            DriverName = r.Driver!.FirstName + " " + r.Driver.LastName,
            DriverEmail = r.Driver.Email ?? string.Empty,
            SessionId = r.SessionId,
            SessionStart = r.Session!.StartTime,
            SessionEnd = r.Session.EndTime,
            TrackName = r.Session.Track!.Name,
            SessionTypeId = r.Session.SessionTypeId,
            SessionTypeName = r.Session.SessionType!.Name,
            KartCode = r.Session.Kart!.Code,
            TotalPrice = r.TotalPrice,
            Status = r.Status,
            Equipment = r.ReservationEquipments.Select(e => new ReservationEquipmentDto
            {
                EquipmentTypeId = e.EquipmentTypeId,
                Name = e.EquipmentType!.Name,
                AdditionalPrice = e.EquipmentType.AdditionalPrice
            }).ToList(),
            ReviewedByName = r.ReviewedByUser != null
                ? r.ReviewedByUser.FirstName + " " + r.ReviewedByUser.LastName
                : null,
            ReviewedAt = r.ReviewedAt,
            RejectionReason = r.RejectionReason,
            PaymentStatus = _context.Payments
                .Where(p => p.ReservationId == r.Id)
                .OrderByDescending(p => p.CreatedAt)
                .Select(p => (PaymentStatus?)p.Status)
                .FirstOrDefault(),
            CreatedAt = r.CreatedAt
        });
    }
}