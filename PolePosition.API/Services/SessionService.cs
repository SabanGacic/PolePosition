using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;

namespace PolePosition.API.Services;

public interface ISessionService
{
    Task<PagedResult<SessionDto>> GetAsync(SessionSearchQuery query);
    Task<SessionDto> GetByIdAsync(int id);
    Task<SessionDto> CreateAsync(SessionUpsertDto dto);
    Task<SessionDto> UpdateAsync(int id, SessionUpsertDto dto);
    Task<SessionDto> ConfirmAsync(int id);
    Task<SessionDto> CompleteAsync(int id);
    Task<SessionDto> CancelAsync(int id);
    Task DeleteAsync(int id);
}

public class SessionService : ISessionService
{
    private static readonly TimeSpan MinDuration = TimeSpan.FromMinutes(10);
    private static readonly TimeSpan MaxDuration = TimeSpan.FromHours(4);

    private readonly ApplicationDbContext _context;
    private readonly UserManager<ApplicationUser> _userManager;

    public SessionService(ApplicationDbContext context, UserManager<ApplicationUser> userManager)
    {
        _context = context;
        _userManager = userManager;
    }

    public async Task<PagedResult<SessionDto>> GetAsync(SessionSearchQuery query)
    {
        var sessions = _context.Sessions.AsNoTracking().AsQueryable();

        if (query.TrackId.HasValue)
            sessions = sessions.Where(s => s.TrackId == query.TrackId.Value);

        if (query.SessionTypeId.HasValue)
            sessions = sessions.Where(s => s.SessionTypeId == query.SessionTypeId.Value);

        if (query.KartId.HasValue)
            sessions = sessions.Where(s => s.KartId == query.KartId.Value);

        if (!string.IsNullOrWhiteSpace(query.InstructorId))
            sessions = sessions.Where(s => s.InstructorId == query.InstructorId);

        if (query.Status.HasValue)
            sessions = sessions.Where(s => s.Status == query.Status.Value);

        if (query.From.HasValue)
            sessions = sessions.Where(s => s.StartTime >= query.From.Value);

        if (query.To.HasValue)
            sessions = sessions.Where(s => s.StartTime <= query.To.Value);

        if (query.AvailableOnly == true)
        {
            var now = DateTime.UtcNow;
            sessions = sessions.Where(s =>
                s.Status == SessionStatus.Confirmed &&
                s.StartTime > now &&
                !_context.Reservations.Any(r => r.SessionId == s.Id && r.Status != ReservationStatus.Cancelled));
        }

        var totalCount = await sessions.CountAsync();

        var items = await Project(sessions.OrderBy(s => s.StartTime)
                .Skip((query.Page - 1) * query.PageSize)
                .Take(query.PageSize))
            .ToListAsync();

        return new PagedResult<SessionDto>
        {
            Items = items,
            TotalCount = totalCount,
            Page = query.Page,
            PageSize = query.PageSize
        };
    }

    public async Task<SessionDto> GetByIdAsync(int id)
    {
        return await Project(_context.Sessions.AsNoTracking().Where(s => s.Id == id))
            .FirstOrDefaultAsync()
            ?? throw new NotFoundException("Termin nije pronađen.");
    }

    public async Task<SessionDto> CreateAsync(SessionUpsertDto dto)
    {
        await ValidateAsync(dto, null);

        var session = new Session
        {
            TrackId = dto.TrackId,
            SessionTypeId = dto.SessionTypeId,
            KartId = dto.KartId,
            InstructorId = string.IsNullOrWhiteSpace(dto.InstructorId) ? null : dto.InstructorId,
            StartTime = dto.StartTime,
            EndTime = dto.EndTime,
            Price = dto.Price,
            Status = SessionStatus.Pending
        };

        _context.Sessions.Add(session);
        await _context.SaveChangesAsync();

        return await GetByIdAsync(session.Id);
    }

    public async Task<SessionDto> UpdateAsync(int id, SessionUpsertDto dto)
    {
        var session = await FindAsync(id);

        if (session.Status is SessionStatus.Completed or SessionStatus.Cancelled)
            throw new BusinessException("Završen ili otkazan termin nije moguće mijenjati.");

        if (await HasActiveReservationsAsync(id))
            throw new BusinessException("Termin ima aktivne rezervacije. Otkažite termin ili rezervacije prije izmjene.");

        await ValidateAsync(dto, id);

        session.TrackId = dto.TrackId;
        session.SessionTypeId = dto.SessionTypeId;
        session.KartId = dto.KartId;
        session.InstructorId = string.IsNullOrWhiteSpace(dto.InstructorId) ? null : dto.InstructorId;
        session.StartTime = dto.StartTime;
        session.EndTime = dto.EndTime;
        session.Price = dto.Price;

        await _context.SaveChangesAsync();
        return await GetByIdAsync(id);
    }

    public async Task<SessionDto> ConfirmAsync(int id)
    {
        var session = await FindAsync(id);

        StateMachines.Session.EnsureTransition(session.Status, SessionStatus.Confirmed, "Termin");

        if (session.StartTime <= DateTime.UtcNow)
            throw new BusinessException("Termin je već počeo i nije ga moguće potvrditi.");

        session.Status = SessionStatus.Confirmed;
        await _context.SaveChangesAsync();
        return await GetByIdAsync(id);
    }

    public async Task<SessionDto> CompleteAsync(int id)
    {
        var session = await FindAsync(id);

        StateMachines.Session.EnsureTransition(session.Status, SessionStatus.Completed, "Termin");

        if (session.StartTime > DateTime.UtcNow)
            throw new BusinessException("Termin još nije počeo.");

        session.Status = SessionStatus.Completed;

        var reservations = await _context.Reservations
            .Where(r => r.SessionId == id && r.Status == ReservationStatus.Confirmed)
            .ToListAsync();

        foreach (var reservation in reservations)
            reservation.Status = ReservationStatus.Completed;

        var driverIds = reservations.Select(r => r.DriverId).Distinct().ToList();
        var drivers = await _context.Users.Where(u => driverIds.Contains(u.Id)).ToListAsync();

        foreach (var driver in drivers)
            driver.TotalSessionsCompleted++;

        await _context.SaveChangesAsync();
        return await GetByIdAsync(id);
    }

    public async Task<SessionDto> CancelAsync(int id)
    {
        var session = await FindAsync(id);

        StateMachines.Session.EnsureTransition(session.Status, SessionStatus.Cancelled, "Termin");

        session.Status = SessionStatus.Cancelled;

        var reservations = await _context.Reservations
            .Where(r => r.SessionId == id &&
                        (r.Status == ReservationStatus.Pending || r.Status == ReservationStatus.Confirmed))
            .ToListAsync();

        foreach (var reservation in reservations)
        {
            reservation.Status = ReservationStatus.Cancelled;
            reservation.RejectionReason = "Termin je otkazan.";

            _context.Notifications.Add(new Notification
            {
                UserId = reservation.DriverId,
                Title = "Termin otkazan",
                Text = $"Termin zakazan za {session.StartTime:dd.MM.yyyy HH:mm} (UTC) je otkazan."
            });
        }

        await _context.SaveChangesAsync();
        return await GetByIdAsync(id);
    }

    public async Task DeleteAsync(int id)
    {
        var session = await FindAsync(id);

        var isUsed = await _context.Reservations.AnyAsync(r => r.SessionId == id)
            || await _context.IncidentRecords.AnyAsync(i => i.SessionId == id)
            || await _context.LapResults.AnyAsync(l => l.SessionId == id);

        if (isUsed)
            throw new BusinessException("Termin ima rezervacije, incidente ili rezultate i ne može se obrisati. Otkažite ga umjesto brisanja.");

        _context.Sessions.Remove(session);
        await _context.SaveChangesAsync();
    }

    private async Task<Session> FindAsync(int id)
    {
        return await _context.Sessions.FirstOrDefaultAsync(s => s.Id == id)
            ?? throw new NotFoundException("Termin nije pronađen.");
    }

    private Task<bool> HasActiveReservationsAsync(int sessionId)
    {
        return _context.Reservations.AnyAsync(r =>
            r.SessionId == sessionId && r.Status != ReservationStatus.Cancelled);
    }

    private async Task ValidateAsync(SessionUpsertDto dto, int? excludeId)
    {
        if (dto.StartTime == default || dto.EndTime == default)
            throw new BusinessException("Unesite vrijeme početka i završetka.");

        if (dto.StartTime <= DateTime.UtcNow)
            throw new BusinessException("Termin mora počinjati u budućnosti.");

        if (dto.EndTime <= dto.StartTime)
            throw new BusinessException("Vrijeme završetka mora biti nakon početka.");

        var duration = dto.EndTime - dto.StartTime;
        if (duration < MinDuration || duration > MaxDuration)
            throw new BusinessException("Termin mora trajati između 10 minuta i 4 sata.");

        if (!await _context.Tracks.AnyAsync(t => t.Id == dto.TrackId))
            throw new BusinessException("Odabrana staza ne postoji.");

        if (!await _context.SessionTypes.AnyAsync(t => t.Id == dto.SessionTypeId))
            throw new BusinessException("Odabrani tip termina ne postoji.");

        var kart = await _context.Karts.AsNoTracking().FirstOrDefaultAsync(k => k.Id == dto.KartId)
            ?? throw new BusinessException("Odabrani kart ne postoji.");

        if (kart.TrackId != dto.TrackId)
            throw new BusinessException("Odabrani kart ne pripada odabranoj stazi.");

        if (kart.Status == KartStatus.OutOfService)
            throw new BusinessException("Odabrani kart je van upotrebe.");

        var hasOpenMaintenance = await _context.MaintenanceRecords.AnyAsync(m =>
            m.KartId == dto.KartId && m.CompletedDate == null && m.ScheduledDate < dto.EndTime);

        if (hasOpenMaintenance)
            throw new BusinessException("Kart je u održavanju u odabranom periodu.");

        var kartBusy = await _context.Sessions.AnyAsync(s =>
            s.KartId == dto.KartId &&
            (excludeId == null || s.Id != excludeId) &&
            s.Status != SessionStatus.Cancelled &&
            s.StartTime < dto.EndTime && s.EndTime > dto.StartTime);

        if (kartBusy)
            throw new BusinessException("Kart je već zauzet u odabranom terminu.");

        if (!string.IsNullOrWhiteSpace(dto.InstructorId))
        {
            var instructor = await _userManager.FindByIdAsync(dto.InstructorId);
            if (instructor == null || !await _userManager.IsInRoleAsync(instructor, "Instructor"))
                throw new BusinessException("Odabrani instruktor ne postoji.");

            var instructorBusy = await _context.Sessions.AnyAsync(s =>
                s.InstructorId == dto.InstructorId &&
                (excludeId == null || s.Id != excludeId) &&
                s.Status != SessionStatus.Cancelled &&
                s.StartTime < dto.EndTime && s.EndTime > dto.StartTime);

            if (instructorBusy)
                throw new BusinessException("Instruktor je već zauzet u odabranom terminu.");
        }
    }

    private IQueryable<SessionDto> Project(IQueryable<Session> sessions)
    {
        return sessions.Select(s => new SessionDto
        {
            Id = s.Id,
            TrackId = s.TrackId,
            TrackName = s.Track!.Name,
            SessionTypeId = s.SessionTypeId,
            SessionTypeName = s.SessionType!.Name,
            KartId = s.KartId,
            KartCode = s.Kart!.Code,
            InstructorId = s.InstructorId,
            InstructorName = s.Instructor != null
                ? s.Instructor.FirstName + " " + s.Instructor.LastName
                : null,
            StartTime = s.StartTime,
            EndTime = s.EndTime,
            Price = s.Price,
            Status = s.Status,
            IsBooked = _context.Reservations.Any(r =>
                r.SessionId == s.Id && r.Status != ReservationStatus.Cancelled)
        });
    }
}