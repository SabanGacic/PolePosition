using System.ComponentModel.DataAnnotations;
using PolePosition.API.Common;
using PolePosition.API.Models;

namespace PolePosition.API.DTOs;

public class KartDto
{
    public int Id { get; set; }
    public string Code { get; set; } = string.Empty;
    public string Model { get; set; } = string.Empty;
    public int TrackId { get; set; }
    public string TrackName { get; set; } = string.Empty;
    public KartStatus Status { get; set; }
}

public class KartUpsertDto
{
    [Required(ErrorMessage = "Unesite šifru karta u formatu K-01 (najviše 20 znakova).")]
    [StringLength(20, ErrorMessage = "Šifra karta može imati najviše 20 znakova.")]
    public string Code { get; set; } = string.Empty;

    [Required(ErrorMessage = "Unesite model karta (najviše 100 znakova).")]
    [StringLength(100, ErrorMessage = "Model karta može imati najviše 100 znakova.")]
    public string Model { get; set; } = string.Empty;

    [Range(1, int.MaxValue, ErrorMessage = "Odaberite stazu.")]
    public int TrackId { get; set; }

    [EnumDataType(typeof(KartStatus), ErrorMessage = "Odaberite ispravan status karta.")]
    public KartStatus Status { get; set; } = KartStatus.Available;
}

public class KartSearchQuery : PagedQuery
{
    public string? Search { get; set; }
    public int? TrackId { get; set; }
    public KartStatus? Status { get; set; }
}