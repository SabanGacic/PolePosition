using System.ComponentModel.DataAnnotations;
using PolePosition.API.Common;

namespace PolePosition.API.DTOs;

public class MaintenanceDto
{
    public int Id { get; set; }
    public int KartId { get; set; }
    public string KartCode { get; set; } = string.Empty;
    public DateTime ScheduledDate { get; set; }
    public DateTime? CompletedDate { get; set; }
    public bool IsCompleted { get; set; }
    public string Description { get; set; } = string.Empty;
}

public class MaintenanceCreateDto
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite kart.")]
    public int KartId { get; set; }

    public DateTime ScheduledDate { get; set; }

    [Required(ErrorMessage = "Unesite opis održavanja (najviše 500 znakova).")]
    [StringLength(500, ErrorMessage = "Opis može imati najviše 500 znakova.")]
    public string Description { get; set; } = string.Empty;
}

public class MaintenanceUpdateDto
{
    public DateTime ScheduledDate { get; set; }

    [Required(ErrorMessage = "Unesite opis održavanja (najviše 500 znakova).")]
    [StringLength(500, ErrorMessage = "Opis može imati najviše 500 znakova.")]
    public string Description { get; set; } = string.Empty;
}

public class MaintenanceSearchQuery : PagedQuery
{
    public int? KartId { get; set; }
    public bool? IsCompleted { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
}