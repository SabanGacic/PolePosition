namespace PolePosition.API.DTOs;

public class RevenueRowDto
{
    public string SessionTypeName { get; set; } = string.Empty;
    public int PaymentsCount { get; set; }
    public decimal Gross { get; set; }
    public decimal Refunded { get; set; }
    public decimal Net => Gross - Refunded;
}