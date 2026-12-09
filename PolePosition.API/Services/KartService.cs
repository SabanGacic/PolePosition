using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;

namespace PolePosition.API.Services;

public interface IKartService
{
    Task<PagedResult<KartDto>> GetAsync(KartSearchQuery query);
    Task<KartDto> GetByIdAsync(int id);
    Task<KartDto> CreateAsync(KartUpsertDto dto);
    Task<KartDto> UpdateAsync(int id, KartUpsertDto dto);
    Task DeleteAsync(int id);
}

public class KartService : IKartService
{
    private readonly ApplicationDbContext _context;

    public KartService(ApplicationDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<KartDto>> GetAsync(KartSearchQuery query)
    {
        var karts = _context.Karts.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(query.Search))
        {
            var search = query.Search.Trim();
            karts = karts.Where(k => k.Code.Contains(search) || k.Model.Contains(search));
        }

        if (query.TrackId.HasValue)
        {
            karts = karts.Where(k => k.TrackId == query.TrackId.Value);
        }

        if (query.Status.HasValue)
        {
            karts = karts.Where(k => k.Status == query.Status.Value);
        }

        var totalCount = await karts.CountAsync();

        var items = await karts
            .OrderBy(k => k.Code)
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .Select(k => new KartDto
            {
                Id = k.Id,
                Code = k.Code,
                Model = k.Model,
                TrackId = k.TrackId,
                TrackName = k.Track!.Name,
                Status = k.Status
            })
            .ToListAsync();

        return new PagedResult<KartDto>
        {
            Items = items,
            TotalCount = totalCount,
            Page = query.Page,
            PageSize = query.PageSize
        };
    }

    public async Task<KartDto> GetByIdAsync(int id)
    {
        var kart = await _context.Karts.AsNoTracking()
            .Include(k => k.Track)
            .FirstOrDefaultAsync(k => k.Id == id)
            ?? throw new NotFoundException("Kart nije pronađen.");

        return ToDto(kart);
    }

    public async Task<KartDto> CreateAsync(KartUpsertDto dto)
    {
        var track = await GetTrackAsync(dto.TrackId);
        await EnsureCodeIsUniqueAsync(dto.Code, null);

        var kart = new Kart
        {
            Code = dto.Code.Trim(),
            Model = dto.Model.Trim(),
            TrackId = dto.TrackId,
            Status = dto.Status
        };

        _context.Karts.Add(kart);
        await _context.SaveChangesAsync();

        kart.Track = track;
        return ToDto(kart);
    }

    public async Task<KartDto> UpdateAsync(int id, KartUpsertDto dto)
    {
        var kart = await _context.Karts.FirstOrDefaultAsync(k => k.Id == id)
            ?? throw new NotFoundException("Kart nije pronađen.");

        var track = await GetTrackAsync(dto.TrackId);
        await EnsureCodeIsUniqueAsync(dto.Code, id);

        kart.Code = dto.Code.Trim();
        kart.Model = dto.Model.Trim();
        kart.TrackId = dto.TrackId;
        kart.Status = dto.Status;

        await _context.SaveChangesAsync();

        kart.Track = track;
        return ToDto(kart);
    }

    public async Task DeleteAsync(int id)
    {
        var kart = await _context.Karts.FirstOrDefaultAsync(k => k.Id == id)
            ?? throw new NotFoundException("Kart nije pronađen.");

        var isUsed = await _context.Sessions.AnyAsync(s => s.KartId == id);

        if (isUsed)
        {
            throw new BusinessException("Kart nije moguće obrisati jer je dodijeljen terminima. Postavite status na 'Van upotrebe'.");
        }

        _context.Karts.Remove(kart);
        await _context.SaveChangesAsync();
    }

    private async Task<Track> GetTrackAsync(int trackId)
    {
        return await _context.Tracks.AsNoTracking().FirstOrDefaultAsync(t => t.Id == trackId)
            ?? throw new BusinessException("Odabrana staza ne postoji.");
    }

    private async Task EnsureCodeIsUniqueAsync(string code, int? excludeId)
    {
        var normalized = code.Trim();
        var exists = await _context.Karts
            .AnyAsync(k => k.Code == normalized && (excludeId == null || k.Id != excludeId));

        if (exists)
        {
            throw new BusinessException("Kart s tom šifrom već postoji.");
        }
    }

    private static KartDto ToDto(Kart kart) => new()
    {
        Id = kart.Id,
        Code = kart.Code,
        Model = kart.Model,
        TrackId = kart.TrackId,
        TrackName = kart.Track?.Name ?? string.Empty,
        Status = kart.Status
    };
}