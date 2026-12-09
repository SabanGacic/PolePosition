using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;

namespace PolePosition.API.Services;

public interface IRecommendationService
{
    Task<List<RecommendationDto>> GetAsync(string userId, int trackId);
}

public class RecommendationService : IRecommendationService
{
    private const int MinSessionsForSkill = 2;
    private const int PopularityDays = 90;
    private const double TrainingThreshold = 0.33;
    private const double RaceThreshold = 0.66;

    private readonly ApplicationDbContext _context;

    public RecommendationService(ApplicationDbContext context)
    {
        _context = context;
    }

    public async Task<List<RecommendationDto>> GetAsync(string userId, int trackId)
    {
        var track = await _context.Tracks.AsNoTracking().FirstOrDefaultAsync(t => t.Id == trackId)
            ?? throw new NotFoundException("Staza nije pronađena.");

        var types = await _context.SessionTypes.AsNoTracking()
            .Where(t => t.Name == SessionTypeNames.Training ||
                        t.Name == SessionTypeNames.Race ||
                        t.Name == SessionTypeNames.FreeRide)
            .ToDictionaryAsync(t => t.Name);

        var result = new List<RecommendationDto>();

        var contentBased = await BuildContentBasedAsync(userId, track, types);
        if (contentBased != null)
            result.Add(contentBased);

        var popular = await BuildPopularityBasedAsync(track);
        if (popular != null && popular.SessionTypeId != contentBased?.SessionTypeId)
            result.Add(popular);

        foreach (var item in result)
        {
            _context.RecommendationLogs.Add(new RecommendationLog
            {
                UserId = userId,
                RecommendedSessionTypeId = item.SessionTypeId,
                Reason = item.Reason
            });
        }

        if (result.Count > 0)
            await _context.SaveChangesAsync();

        return result;
    }

    private async Task<RecommendationDto?> BuildContentBasedAsync(
        string userId, Track track, Dictionary<string, SessionType> types)
    {
        var laps = await _context.LapResults.AsNoTracking()
            .Where(l => l.Session!.TrackId == track.Id)
            .Select(l => new { l.DriverId, l.LapTime })
            .ToListAsync();

        var perDriver = laps
            .GroupBy(l => l.DriverId)
            .ToDictionary(g => g.Key, g => new { Avg = g.Average(x => x.LapTime.TotalSeconds), Count = g.Count() });

        if (!perDriver.TryGetValue(userId, out var mine) || mine.Count < MinSessionsForSkill)
            return null;

        var others = perDriver.Where(p => p.Key != userId).Select(p => p.Value.Avg).ToList();
        if (others.Count == 0)
            return null;

        var slowerThanMe = others.Count(o => o > mine.Avg) / (double)others.Count;
        var fasterThanMe = others.Count(o => o < mine.Avg) / (double)others.Count;

        string typeName;
        string reason;

        if (slowerThanMe < TrainingThreshold)
        {
            typeName = SessionTypeNames.Training;
            reason = $"Vaš prosjek kruga ({mine.Avg:0.0} s) je sporiji od {fasterThanMe:P0} vozača na stazi {track.Name}. Preporučujemo obuku s instruktorom.";
        }
        else if (slowerThanMe >= RaceThreshold)
        {
            typeName = SessionTypeNames.Race;
            reason = $"Brži ste od {slowerThanMe:P0} vozača na stazi {track.Name} (prosjek kruga {mine.Avg:0.0} s, {mine.Count} sesija). Spremni ste za trku.";
        }
        else
        {
            typeName = SessionTypeNames.FreeRide;
            reason = $"Vaš prosjek kruga ({mine.Avg:0.0} s) je u sredini u odnosu na ostale vozače na stazi {track.Name}. Slobodna vožnja je dobar način za napredak.";
        }

        if (!types.TryGetValue(typeName, out var type))
            throw new BusinessException($"Tip sesije \"{typeName}\" ne postoji u šifrarniku.");

        return new RecommendationDto
        {
            SessionTypeId = type.Id,
            SessionTypeName = type.Name,
            Source = RecommendationSource.ContentBased,
            Reason = reason
        };
    }

    private async Task<RecommendationDto?> BuildPopularityBasedAsync(Track track)
    {
        var since = DateTime.UtcNow.AddDays(-PopularityDays);

        var top = await _context.Reservations.AsNoTracking()
            .Where(r => r.Status != ReservationStatus.Cancelled &&
                        r.Session!.TrackId == track.Id &&
                        r.CreatedAt >= since)
            .GroupBy(r => new { r.Session!.SessionTypeId, r.Session.SessionType!.Name })
            .Select(g => new { g.Key.SessionTypeId, g.Key.Name, Count = g.Count() })
            .OrderByDescending(x => x.Count)
            .FirstOrDefaultAsync();

        if (top == null)
            return null;

        return new RecommendationDto
        {
            SessionTypeId = top.SessionTypeId,
            SessionTypeName = top.Name,
            Source = RecommendationSource.PopularityBased,
            Reason = $"\"{top.Name}\" je najtraženiji tip sesije na stazi {track.Name} u zadnjih {PopularityDays} dana ({top.Count} rezervacija)."
        };
    }
}