using System.ComponentModel.DataAnnotations;
using PolePosition.API.Common;
using PolePosition.API.Models;

namespace PolePosition.API.DTOs;

public class ReservationEquipmentDto
{
    public int EquipmentTypeId { get; set; }
    public string Name { get; set; } = string.Empty;
    public decimal AdditionalPrice { get; set; }
}

public class ReservationDto
{
    public int Id { get; set; }
    public string DriverId { get; set; } = string.Empty;
    public string DriverName { get; set; } = string.Empty;
    public string DriverEmail { get; set; } = string.Empty;
    public int SessionId { get; set; }
    public DateTime SessionStart { get; set; }
    public DateTime SessionEnd { get; set; }
    public string TrackName { get; set; } = string.Empty;
    public int SessionTypeId { get; set; }
    public string SessionTypeName { get; set; } = string.Empty;
    public string KartCode { get; set; } = string.Empty;
    public decimal TotalPrice { get; set; }
    public ReservationStatus Status { get; set; }
    public List<ReservationEquipmentDto> Equipment { get; set; } = new();
    public string? ReviewedByName { get; set; }
    public DateTime? ReviewedAt { get; set; }
    public string? RejectionReason { get; set; }
    public PaymentStatus? PaymentStatus { get; set; }
    public bool IsPaid => PaymentStatus == PolePosition.API.Models.PaymentStatus.Completed;
    public DateTime CreatedAt { get; set; }
}

public class ReservationCreateDto
{
    [Range(1, int.MaxValue, ErrorMessage = "Odaberite termin.")]
    public int SessionId { get; set; }

    public List<int> EquipmentTypeIds { get; set; } = new();

    // Samo za administratora: vozač za kojeg se pravi rezervacija
    public string? DriverId { get; set; }
}

public class ReservationRejectDto
{
    [Required(ErrorMessage = "Unesite razlog odbijanja (najviše 500 znakova).")]
    [StringLength(500, ErrorMessage = "Razlog može imati najviše 500 znakova.")]
    public string Reason { get; set; } = string.Empty;
}

public class ReservationSearchQuery : PagedQuery
{
    public ReservationStatus? Status { get; set; }
    public int? SessionTypeId { get; set; }
    public int? SessionId { get; set; }
    public string? DriverId { get; set; }
    public string? Search { get; set; }
    public DateTime? From { get; set; }
    public DateTime? To { get; set; }
}