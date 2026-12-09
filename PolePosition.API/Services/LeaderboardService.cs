using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;

namespace PolePosition.API.Services;

public interface ILeaderboardService
{
    Task<LeaderboardDto> GetAsync(LeaderboardQuery query, string userId);
}

public class LeaderboardService : ILeaderboardService
{
    private readonly ApplicationDbContext _context;

    public LeaderboardService(ApplicationDbContext context)
    {
        _context = context;
    }

    public async Task<LeaderboardDto> GetAsync(LeaderboardQuery query, string userId)
    {
        var track = await _context.Tracks.AsNoTracking().FirstOrDefaultAsync(t => t.Id == query.TrackId)
            ?? throw new NotFoundException("Staza nije pronađena.");

        var results = _context.LapResults.AsNoTracking()
            .Where(l => l.Session!.TrackId == query.TrackId);

        int? year = null;
        int? month = null;

        if (query.Period == LeaderboardPeriod.Month)
        {
            var now = DateTime.UtcNow;
            year = query.Year ?? now.Year;
            month = query.Month ?? now.Month;

            if (month < 1 || month > 12 || year < 2000 || year > 2100)
                throw new BusinessException("Neispravan mjesec ili godina.");

            var start = new DateTime(year.Value, month.Value, 1, 0, 0, 0, DateTimeKind.Utc);
            var end = start.AddMonths(1);

            results = results.Where(l => l.Session!.StartTime >= start && l.Session.StartTime < end);
        }

        var rows = await results.Select(l => new { l.DriverId, l.LapTime }).ToListAsync();

        var ranking = rows
            .GroupBy(r => r.DriverId)
            .Select(g => new { DriverId = g.Key, Best = g.Min(x => x.LapTime), Count = g.Count() })
            .OrderBy(x => x.Best).ThenBy(x => x.DriverId)
            .Select((x, i) => new { x.DriverId, x.Best, x.Count, Rank = i + 1 })
            .ToList();

        var pageItems = ranking
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .ToList();

        var ids = pageItems.Select(x => x.DriverId).Append(userId).Distinct().ToList();
        var names = await _context.Users.AsNoTracking()
            .Where(u => ids.Contains(u.Id))
            .ToDictionaryAsync(u => u.Id, u => u.FirstName + " " + u.LastName);

        LeaderboardEntryDto ToEntry(string driverId, TimeSpan best, int count, int rank)
        {
            var ms = LapTimeFormatter.ToMs(best);
            return new LeaderboardEntryDto
            {
                Rank = rank,
                DriverId = driverId,
                DriverName = names.GetValueOrDefault(driverId, string.Empty),
                BestLapMs = ms,
                BestLapText = LapTimeFormatter.ToText(ms),
                ResultsCount = count,
                IsCurrentUser = driverId == userId
            };
        }

        var me = ranking.FirstOrDefault(x => x.DriverId == userId);

        return new LeaderboardDto
        {
            TrackId = track.Id,
            TrackName = track.Name,
            Period = query.Period,
            Year = year,
            Month = month,
            Entries = new PagedResult<LeaderboardEntryDto>
            {
                Items = pageItems.Select(x => ToEntry(x.DriverId, x.Best, x.Count, x.Rank)).ToList(),
                TotalCount = ranking.Count,
                Page = query.Page,
                PageSize = query.PageSize
            },
            Me = me == null ? null : ToEntry(me.DriverId, me.Best, me.Count, me.Rank)
        };
    }
}