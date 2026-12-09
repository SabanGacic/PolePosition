using System.ComponentModel.DataAnnotations;
using PolePosition.API.Common;
using PolePosition.API.Models;

namespace PolePosition.API.DTOs;

public class SessionDto
{
    public int Id { get; set; }
    public int TrackId { get; set; }
    public string TrackName { get; set; } = string.Empty;
    public int SessionTypeId { get; set; }
    public string SessionTypeName { get; set; } = string.Empty;
    public int KartId { get; set; }
    public string KartCode { get; set; } = string.Empty;
    public string? InstructorId { get; set; }
    public string? InstructorName { get; set; }
    public DateTime StartTime { get; set; }
    public DateTime EndTime { get; set; }
    public decimal Price { get; set; }
    public SessionStatus Status { get; set; }
    public bool IsBooked { get; set; }
}

public class SessionUpsertDto
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite stazu.")]
    public int TrackId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Odaberite tip termina.")]
    public int SessionTypeId { get; set; }

    [Range(1, int.MaxValue, ErrorMessage = "Odaberite kart.")]
    public int KartId { get; set; }

    public string? InstructorId { get; set; }

    public DateTime StartTime { get; set; }
    public DateTime EndTime { get; set; }

    [Range(typeof(decimal), "0", "1000", ErrorMessage = "Cijena mora biti između 0 i 1000 KM.")]
    public decimal Price { get; set; }
}

public class SessionSearchQuery : PagedQuery
{
    public int? TrackId { get; set; }
    public int? SessionTypeId { get; set; }
    public int? KartId { get; set; }
    public string? InstructorId { get; set; }
    public SessionStatus? Status { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
    public bool? AvailableOnly { get; set; }
}