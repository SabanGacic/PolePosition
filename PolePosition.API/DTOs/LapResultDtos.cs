using System.ComponentModel.DataAnnotations;
using PolePosition.API.Common;

namespace PolePosition.API.DTOs;

public static class LapTimeFormatter
{
    public static int ToMs(TimeSpan time) => (int)Math.Round(time.TotalMilliseconds);

    public static string ToText(int ms)
        => $"{ms / 60000}:{ms % 60000 / 1000:00}.{ms % 1000:000}";
}

public class LapResultDto
{
    public int Id { get; set; }
    public int SessionId { get; set; }
    public DateTime SessionStart { get; set; }
    public int TrackId { get; set; }
    public string TrackName { get; set; } = string.Empty;
    public string DriverId { get; set; } = string.Empty;
    public string DriverName { get; set; } = string.Empty;
    public int LapTimeMs { get; set; }
    public string LapTimeText { get; set; } = string.Empty;
    public int Position { get; set; }
}

public class LapResultCreateDto
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite termin.")]
    public int SessionId { get; set; }

    [Required(ErrorMessage = "Odaberite vozača.")]
    public string DriverId { get; set; } = string.Empty;

    [Range(10000, 600000, ErrorMessage = "Vrijeme kruga mora biti između 10 sekundi i 10 minuta (u milisekundama).")]
    public int LapTimeMs { get; set; }
}

public class LapResultUpdateDto
{
    [Range(10000, 600000, ErrorMessage = "Vrijeme kruga mora biti između 10 sekundi i 10 minuta (u milisekundama).")]
    public int LapTimeMs { get; set; }
}

public class LapResultSearchQuery : PagedQuery
{
    public int? SessionId { get; set; }
    public string? DriverId { get; set; }
    public int? TrackId { get; set; }
}

public class BestLapDto
{
    public int TrackId { get; set; }
    public string TrackName { get; set; } = string.Empty;
    public int BestLapMs { get; set; }
    public string BestLapText { get; set; } = string.Empty;
    public int SessionId { get; set; }
    public DateTime Date { get; set; }
}

public class ProgressPointDto
{
    public int SessionId { get; set; }
    public DateTime Date { get; set; }
    public string TrackName { get; set; } = string.Empty;
    public int LapTimeMs { get; set; }
    public int Position { get; set; }
}

public class MyStatsDto
{
    public int TotalResults { get; set; }
    public int AverageLapMs { get; set; }
    public List<BestLapDto> BestLaps { get; set; } = new();
    public List<ProgressPointDto> Progress { get; set; } = new();
}