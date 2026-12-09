using System.ComponentModel.DataAnnotations;
using PolePosition.API.Common;

namespace PolePosition.API.DTOs;

public enum LeaderboardPeriod
{
    AllTime,
    Month
}

public class LeaderboardQuery : PagedQuery
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite stazu.")]
    public int TrackId { get; set; }

    public LeaderboardPeriod Period { get; set; } = LeaderboardPeriod.AllTime;
    public int? Year { get; set; }
    public int? Month { get; set; }
}

public class LeaderboardEntryDto
{
    public int Rank { get; set; }
    public string DriverId { get; set; } = string.Empty;
    public string DriverName { get; set; } = string.Empty;
    public int BestLapMs { get; set; }
    public string BestLapText { get; set; } = string.Empty;
    public int ResultsCount { get; set; }
    public bool IsCurrentUser { get; set; }
}

public class LeaderboardDto
{
    public int TrackId { get; set; }
    public string TrackName { get; set; } = string.Empty;
    public LeaderboardPeriod Period { get; set; }
    public int? Year { get; set; }
    public int? Month { get; set; }
    public PagedResult<LeaderboardEntryDto> Entries { get; set; } = new();
    public LeaderboardEntryDto? Me { get; set; }
}