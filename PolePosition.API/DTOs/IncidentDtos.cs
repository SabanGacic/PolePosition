using System.ComponentModel.DataAnnotations;
using PolePosition.API.Common;

namespace PolePosition.API.DTOs;

public class IncidentDto
{
    public int Id { get; set; }
    public int KartId { get; set; }
    public string KartCode { get; set; } = string.Empty;
    public int? SessionId { get; set; }
    public string Description { get; set; } = string.Empty;
    public DateTime ReportedAt { get; set; }
}

public class IncidentCreateDto
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite kart.")]
    public int KartId { get; set; }

    public int? SessionId { get; set; }

    [Required(ErrorMessage = "Unesite opis incidenta (najviše 1000 znakova).")]
    [StringLength(1000, ErrorMessage = "Opis može imati najviše 1000 znakova.")]
    public string Description { get; set; } = string.Empty;

    public bool MarkKartOutOfService { get; set; }
}

public class IncidentUpdateDto
{
    [Required(ErrorMessage = "Unesite opis incidenta (najviše 1000 znakova).")]
    [StringLength(1000, ErrorMessage = "Opis može imati najviše 1000 znakova.")]
    public string Description { get; set; } = string.Empty;
}

public class IncidentSearchQuery : PagedQuery
{
    public int? KartId { get; set; }
    public int? SessionId { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
}