using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;

namespace PolePosition.API.Services;

public interface IMaintenanceService
{
    Task<PagedResult<MaintenanceDto>> GetAsync(MaintenanceSearchQuery query);
    Task<MaintenanceDto> GetByIdAsync(int id);
    Task<MaintenanceDto> CreateAsync(MaintenanceCreateDto dto);
    Task<MaintenanceDto> UpdateAsync(int id, MaintenanceUpdateDto dto);
    Task<MaintenanceDto> CompleteAsync(int id);
    Task DeleteAsync(int id);
}

public class MaintenanceService : IMaintenanceService
{
    private readonly ApplicationDbContext _context;

    public MaintenanceService(ApplicationDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<MaintenanceDto>> GetAsync(MaintenanceSearchQuery query)
    {
        var records = _context.MaintenanceRecords.AsNoTracking().AsQueryable();

        if (query.KartId.HasValue)
            records = records.Where(m => m.KartId == query.KartId.Value);

        if (query.IsCompleted.HasValue)
            records = records.Where(m => (m.CompletedDate != null) == query.IsCompleted.Value);

        if (query.From.HasValue)
            records = records.Where(m => m.ScheduledDate >= query.From.Value);

        if (query.To.HasValue)
            records = records.Where(m => m.ScheduledDate <= query.To.Value);

        var totalCount = await records.CountAsync();

        var items = await records
            .OrderByDescending(m => m.ScheduledDate)
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .Select(m => new MaintenanceDto
            {
                Id = m.Id,
                KartId = m.KartId,
                KartCode = m.Kart!.Code,
                ScheduledDate = m.ScheduledDate,
                CompletedDate = m.CompletedDate,
                IsCompleted = m.CompletedDate != null,
                Description = m.Description
            })
            .ToListAsync();

        return new PagedResult<MaintenanceDto>
        {
            Items = items,
            TotalCount = totalCount,
            Page = query.Page,
            PageSize = query.PageSize
        };
    }

    public async Task<MaintenanceDto> GetByIdAsync(int id)
    {
        var record = await _context.MaintenanceRecords.AsNoTracking()
            .Include(m => m.Kart)
            .FirstOrDefaultAsync(m => m.Id == id)
            ?? throw new NotFoundException("Zapis o održavanju nije pronađen.");

        return ToDto(record);
    }

    public async Task<MaintenanceDto> CreateAsync(MaintenanceCreateDto dto)
    {
        if (dto.ScheduledDate == default)
            throw new BusinessException("Unesite datum održavanja.");

        var kart = await _context.Karts.FirstOrDefaultAsync(k => k.Id == dto.KartId)
            ?? throw new BusinessException("Odabrani kart ne postoji.");

        var record = new MaintenanceRecord
        {
            KartId = dto.KartId,
            ScheduledDate = dto.ScheduledDate,
            Description = dto.Description.Trim()
        };

        if (record.ScheduledDate <= DateTime.UtcNow && kart.Status == KartStatus.Available)
            kart.Status = KartStatus.InMaintenance;

        _context.MaintenanceRecords.Add(record);
        await _context.SaveChangesAsync();

        record.Kart = kart;
        return ToDto(record);
    }

    public async Task<MaintenanceDto> UpdateAsync(int id, MaintenanceUpdateDto dto)
    {
        if (dto.ScheduledDate == default)
            throw new BusinessException("Unesite datum održavanja.");

        var record = await _context.MaintenanceRecords.Include(m => m.Kart)
            .FirstOrDefaultAsync(m => m.Id == id)
            ?? throw new NotFoundException("Zapis o održavanju nije pronađen.");

        if (record.CompletedDate != null)
            throw new BusinessException("Završeno održavanje nije moguće mijenjati.");

        record.ScheduledDate = dto.ScheduledDate;
        record.Description = dto.Description.Trim();

        if (record.ScheduledDate <= DateTime.UtcNow)
        {
            if (record.Kart!.Status == KartStatus.Available)
                record.Kart.Status = KartStatus.InMaintenance;
        }
        else
        {
            await RestoreKartIfNoOpenMaintenanceAsync(record.Kart!, id);
        }

        await _context.SaveChangesAsync();
        return ToDto(record);
    }

    public async Task<MaintenanceDto> CompleteAsync(int id)
    {
        var record = await _context.MaintenanceRecords.Include(m => m.Kart)
            .FirstOrDefaultAsync(m => m.Id == id)
            ?? throw new NotFoundException("Zapis o održavanju nije pronađen.");

        if (record.CompletedDate != null)
            throw new BusinessException("Održavanje je već završeno.");

        record.CompletedDate = DateTime.UtcNow;
        await RestoreKartIfNoOpenMaintenanceAsync(record.Kart!, id);

        await _context.SaveChangesAsync();
        return ToDto(record);
    }

    public async Task DeleteAsync(int id)
    {
        var record = await _context.MaintenanceRecords.Include(m => m.Kart)
            .FirstOrDefaultAsync(m => m.Id == id)
            ?? throw new NotFoundException("Zapis o održavanju nije pronađen.");

        var wasOpen = record.CompletedDate == null;
        _context.MaintenanceRecords.Remove(record);

        if (wasOpen)
            await RestoreKartIfNoOpenMaintenanceAsync(record.Kart!, id);

        await _context.SaveChangesAsync();
    }

    private async Task RestoreKartIfNoOpenMaintenanceAsync(Kart kart, int excludeRecordId)
    {
        if (kart.Status != KartStatus.InMaintenance)
            return;

        var now = DateTime.UtcNow;
        var stillInMaintenance = await _context.MaintenanceRecords.AnyAsync(m =>
            m.KartId == kart.Id &&
            m.Id != excludeRecordId &&
            m.CompletedDate == null &&
            m.ScheduledDate <= now);

        if (!stillInMaintenance)
            kart.Status = KartStatus.Available;
    }

    private static MaintenanceDto ToDto(MaintenanceRecord m) => new()
    {
        Id = m.Id,
        KartId = m.KartId,
        KartCode = m.Kart?.Code ?? string.Empty,
        ScheduledDate = m.ScheduledDate,
        CompletedDate = m.CompletedDate,
        IsCompleted = m.CompletedDate != null,
        Description = m.Description
    };
}