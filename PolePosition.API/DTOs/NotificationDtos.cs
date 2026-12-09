using PolePosition.API.Common;

namespace PolePosition.API.DTOs;

public class NotificationDto
{
    public int Id { get; set; }
    public string Title { get; set; } = string.Empty;
    public string Text { get; set; } = string.Empty;
    public bool IsRead { get; set; }
    public DateTime CreatedAt { get; set; }
}

public class NotificationSearchQuery : PagedQuery
{
    public bool? IsRead { get; set; }
}