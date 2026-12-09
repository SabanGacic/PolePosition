using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;

namespace PolePosition.API.Services;

public interface IIncidentService
{
    Task<PagedResult<IncidentDto>> GetAsync(IncidentSearchQuery query);
    Task<IncidentDto> GetByIdAsync(int id);
    Task<IncidentDto> CreateAsync(IncidentCreateDto dto);
    Task<IncidentDto> UpdateAsync(int id, IncidentUpdateDto dto);
    Task DeleteAsync(int id);
}

public class IncidentService : IIncidentService
{
    private readonly ApplicationDbContext _context;

    public IncidentService(ApplicationDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<IncidentDto>> GetAsync(IncidentSearchQuery query)
    {
        var incidents = _context.IncidentRecords.AsNoTracking().AsQueryable();

        if (query.KartId.HasValue)
            incidents = incidents.Where(i => i.KartId == query.KartId.Value);

        if (query.SessionId.HasValue)
            incidents = incidents.Where(i => i.SessionId == query.SessionId.Value);

        if (query.From.HasValue)
            incidents = incidents.Where(i => i.ReportedAt >= query.From.Value);

        if (query.To.HasValue)
            incidents = incidents.Where(i => i.ReportedAt <= query.To.Value);

        var totalCount = await incidents.CountAsync();

        var items = await incidents
            .OrderByDescending(i => i.ReportedAt)
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .Select(i => new IncidentDto
            {
                Id = i.Id,
                KartId = i.KartId,
                KartCode = i.Kart!.Code,
                SessionId = i.SessionId,
                Description = i.Description,
                ReportedAt = i.ReportedAt
            })
            .ToListAsync();

        return new PagedResult<IncidentDto>
        {
            Items = items,
            TotalCount = totalCount,
            Page = query.Page,
            PageSize = query.PageSize
        };
    }

    public async Task<IncidentDto> GetByIdAsync(int id)
    {
        var incident = await _context.IncidentRecords.AsNoTracking()
            .Include(i => i.Kart)
            .FirstOrDefaultAsync(i => i.Id == id)
            ?? throw new NotFoundException("Incident nije pronađen.");

        return ToDto(incident);
    }

    public async Task<IncidentDto> CreateAsync(IncidentCreateDto dto)
    {
        var kart = await _context.Karts.FirstOrDefaultAsync(k => k.Id == dto.KartId)
            ?? throw new BusinessException("Odabrani kart ne postoji.");

        if (dto.SessionId.HasValue)
        {
            var session = await _context.Sessions.AsNoTracking()
                .FirstOrDefaultAsync(s => s.Id == dto.SessionId.Value)
                ?? throw new BusinessException("Odabrani termin ne postoji.");

            if (session.KartId != dto.KartId)
                throw new BusinessException("Odabrani termin ne koristi taj kart.");
        }

        var incident = new IncidentRecord
        {
            KartId = dto.KartId,
            SessionId = dto.SessionId,
            Description = dto.Description.Trim(),
            ReportedAt = DateTime.UtcNow
        };

        if (dto.MarkKartOutOfService)
            kart.Status = KartStatus.OutOfService;

        _context.IncidentRecords.Add(incident);
        await _context.SaveChangesAsync();

        incident.Kart = kart;
        return ToDto(incident);
    }

    public async Task<IncidentDto> UpdateAsync(int id, IncidentUpdateDto dto)
    {
        var incident = await _context.IncidentRecords.Include(i => i.Kart)
            .FirstOrDefaultAsync(i => i.Id == id)
            ?? throw new NotFoundException("Incident nije pronađen.");

        incident.Description = dto.Description.Trim();
        await _context.SaveChangesAsync();

        return ToDto(incident);
    }

    public async Task DeleteAsync(int id)
    {
        var incident = await _context.IncidentRecords.FirstOrDefaultAsync(i => i.Id == id)
            ?? throw new NotFoundException("Incident nije pronađen.");

        _context.IncidentRecords.Remove(incident);
        await _context.SaveChangesAsync();
    }

    private static IncidentDto ToDto(IncidentRecord i) => new()
    {
        Id = i.Id,
        KartId = i.KartId,
        KartCode = i.Kart?.Code ?? string.Empty,
        SessionId = i.SessionId,
        Description = i.Description,
        ReportedAt = i.ReportedAt
    };
}