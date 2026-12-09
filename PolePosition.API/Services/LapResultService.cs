using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;

namespace PolePosition.API.Services;

public interface ILapResultService
{
    Task<PagedResult<LapResultDto>> GetAsync(LapResultSearchQuery query, string userId, bool canManage);
    Task<LapResultDto> GetByIdAsync(int id, string userId, bool canManage);
    Task<LapResultDto> CreateAsync(LapResultCreateDto dto, string userId, bool isAdmin);
    Task<LapResultDto> UpdateAsync(int id, LapResultUpdateDto dto, string userId, bool isAdmin);
    Task DeleteAsync(int id, string userId, bool isAdmin);
    Task<MyStatsDto> GetMyStatsAsync(string userId);
}

public class LapResultService : ILapResultService
{
    private readonly ApplicationDbContext _context;

    public LapResultService(ApplicationDbContext context)
    {
        _context = context;
    }

    private sealed record LapRow(
        int Id, int SessionId, DateTime SessionStart, int TrackId, string TrackName,
        string DriverId, string DriverName, TimeSpan LapTime, int Position);

    public async Task<PagedResult<LapResultDto>> GetAsync(LapResultSearchQuery query, string userId, bool canManage)
    {
        var results = _context.LapResults.AsNoTracking().AsQueryable();

        if (!canManage)
            results = results.Where(l => l.DriverId == userId);
        else if (!string.IsNullOrWhiteSpace(query.DriverId))
            results = results.Where(l => l.DriverId == query.DriverId);

        if (query.SessionId.HasValue)
            results = results.Where(l => l.SessionId == query.SessionId.Value);

        if (query.TrackId.HasValue)
            results = results.Where(l => l.Session!.TrackId == query.TrackId.Value);

        var totalCount = await results.CountAsync();

        var rows = await Project(results
                .OrderByDescending(l => l.Session!.StartTime)
                .Skip((query.Page - 1) * query.PageSize)
                .Take(query.PageSize))
            .ToListAsync();

        return new PagedResult<LapResultDto>
        {
            Items = rows.Select(ToDto).ToList(),
            TotalCount = totalCount,
            Page = query.Page,
            PageSize = query.PageSize
        };
    }

    public async Task<LapResultDto> GetByIdAsync(int id, string userId, bool canManage)
    {
        var row = await Project(_context.LapResults.AsNoTracking().Where(l => l.Id == id))
            .FirstOrDefaultAsync();

        if (row == null || (!canManage && row.DriverId != userId))
            throw new NotFoundException("Rezultat nije pronađen.");

        return ToDto(row);
    }

    public async Task<LapResultDto> CreateAsync(LapResultCreateDto dto, string userId, bool isAdmin)
    {
        var session = await _context.Sessions.AsNoTracking().FirstOrDefaultAsync(s => s.Id == dto.SessionId)
            ?? throw new BusinessException("Odabrani termin ne postoji.");

        EnsureCanManage(session, userId, isAdmin);

        if (session.Status != SessionStatus.Completed)
            throw new BusinessException("Rezultate je moguće unijeti samo za završen termin.");

        var participated = await _context.Reservations.AnyAsync(r =>
            r.SessionId == session.Id && r.DriverId == dto.DriverId && r.Status == ReservationStatus.Completed);

        if (!participated)
            throw new BusinessException("Vozač nema završenu rezervaciju za ovaj termin.");

        var exists = await _context.LapResults.AnyAsync(l =>
            l.SessionId == session.Id && l.DriverId == dto.DriverId);

        if (exists)
            throw new BusinessException("Rezultat za tog vozača u ovom terminu već postoji.");

        var result = new LapResult
        {
            SessionId = session.Id,
            DriverId = dto.DriverId,
            LapTime = TimeSpan.FromMilliseconds(dto.LapTimeMs)
        };

        await using var transaction = await _context.Database.BeginTransactionAsync();

        _context.LapResults.Add(result);
        await _context.SaveChangesAsync();

        await RecalculateAsync(session.Id, dto.DriverId);

        _context.Notifications.Add(new Notification
        {
            UserId = dto.DriverId,
            Title = "Rezultati su spremni",
            Text = $"Vaše vrijeme kruga: {LapTimeFormatter.ToText(dto.LapTimeMs)}."
        });

        await _context.SaveChangesAsync();
        await transaction.CommitAsync();

        return await GetByIdAsync(result.Id, userId, true);
    }

    public async Task<LapResultDto> UpdateAsync(int id, LapResultUpdateDto dto, string userId, bool isAdmin)
    {
        var result = await _context.LapResults.Include(l => l.Session)
            .FirstOrDefaultAsync(l => l.Id == id)
            ?? throw new NotFoundException("Rezultat nije pronađen.");

        EnsureCanManage(result.Session!, userId, isAdmin);

        await using var transaction = await _context.Database.BeginTransactionAsync();

        result.LapTime = TimeSpan.FromMilliseconds(dto.LapTimeMs);
        await _context.SaveChangesAsync();

        await RecalculateAsync(result.SessionId, result.DriverId);
        await _context.SaveChangesAsync();
        await transaction.CommitAsync();

        return await GetByIdAsync(id, userId, true);
    }

    public async Task DeleteAsync(int id, string userId, bool isAdmin)
    {
        var result = await _context.LapResults.Include(l => l.Session)
            .FirstOrDefaultAsync(l => l.Id == id)
            ?? throw new NotFoundException("Rezultat nije pronađen.");

        EnsureCanManage(result.Session!, userId, isAdmin);

        var sessionId = result.SessionId;
        var driverId = result.DriverId;

        await using var transaction = await _context.Database.BeginTransactionAsync();

        _context.LapResults.Remove(result);
        await _context.SaveChangesAsync();

        await RecalculateAsync(sessionId, driverId);
        await _context.SaveChangesAsync();
        await transaction.CommitAsync();
    }

    public async Task<MyStatsDto> GetMyStatsAsync(string userId)
    {
        var rows = await _context.LapResults.AsNoTracking()
            .Where(l => l.DriverId == userId)
            .OrderBy(l => l.Session!.StartTime)
            .Select(l => new
            {
                l.SessionId,
                SessionStart = l.Session!.StartTime,
                TrackId = l.Session.TrackId,
                TrackName = l.Session.Track!.Name,
                l.LapTime,
                l.Position
            })
            .ToListAsync();

        var stats = new MyStatsDto
        {
            TotalResults = rows.Count,
            AverageLapMs = rows.Count == 0 ? 0 : (int)Math.Round(rows.Average(r => r.LapTime.TotalMilliseconds))
        };

        stats.BestLaps = rows
            .GroupBy(r => r.TrackId)
            .Select(g =>
            {
                var best = g.OrderBy(r => r.LapTime).First();
                var ms = LapTimeFormatter.ToMs(best.LapTime);
                return new BestLapDto
                {
                    TrackId = best.TrackId,
                    TrackName = best.TrackName,
                    BestLapMs = ms,
                    BestLapText = LapTimeFormatter.ToText(ms),
                    SessionId = best.SessionId,
                    Date = best.SessionStart
                };
            })
            .ToList();

        stats.Progress = rows
            .Select(r => new ProgressPointDto
            {
                SessionId = r.SessionId,
                Date = r.SessionStart,
                TrackName = r.TrackName,
                LapTimeMs = LapTimeFormatter.ToMs(r.LapTime),
                Position = r.Position
            })
            .ToList();

        return stats;
    }

    private static void EnsureCanManage(Session session, string userId, bool isAdmin)
    {
        if (!isAdmin && session.InstructorId != userId)
            throw new BusinessException("Rezultate može unositi administrator ili instruktor dodijeljen ovom terminu.");
    }

    private async Task RecalculateAsync(int sessionId, string driverId)
    {
        var results = await _context.LapResults
            .Where(l => l.SessionId == sessionId)
            .OrderBy(l => l.LapTime).ThenBy(l => l.Id)
            .ToListAsync();

        for (var i = 0; i < results.Count; i++)
            results[i].Position = i + 1;

        var laps = await _context.LapResults
            .Where(l => l.DriverId == driverId)
            .Select(l => l.LapTime)
            .ToListAsync();

        var driver = await _context.Users.FirstOrDefaultAsync(u => u.Id == driverId);
        if (driver != null)
            driver.AverageLapTime = laps.Count == 0 ? 0 : laps.Average(t => t.TotalSeconds);
    }

    private static IQueryable<LapRow> Project(IQueryable<LapResult> results)
    {
        return results.Select(l => new LapRow(
            l.Id,
            l.SessionId,
            l.Session!.StartTime,
            l.Session.TrackId,
            l.Session.Track!.Name,
            l.DriverId,
            l.Driver!.FirstName + " " + l.Driver.LastName,
            l.LapTime,
            l.Position));
    }

    private static LapResultDto ToDto(LapRow r)
    {
        var ms = LapTimeFormatter.ToMs(r.LapTime);
        return new LapResultDto
        {
            Id = r.Id,
            SessionId = r.SessionId,
            SessionStart = r.SessionStart,
            TrackId = r.TrackId,
            TrackName = r.TrackName,
            DriverId = r.DriverId,
            DriverName = r.DriverName,
            LapTimeMs = ms,
            LapTimeText = LapTimeFormatter.ToText(ms),
            Position = r.Position
        };
    }
}