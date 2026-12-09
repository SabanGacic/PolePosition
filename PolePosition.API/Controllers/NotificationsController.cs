using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class NotificationsController : ControllerBase
{
    private readonly INotificationService _service;

    public NotificationsController(INotificationService service)
    {
        _service = service;
    }

    [HttpGet]
    public async Task<ActionResult<PagedResult<NotificationDto>>> Get([FromQuery] NotificationSearchQuery query)
        => Ok(await _service.GetAsync(query, User.GetUserId()));

    [HttpGet("unread-count")]
    public async Task<ActionResult<object>> GetUnreadCount()
        => Ok(new { count = await _service.GetUnreadCountAsync(User.GetUserId()) });

    [HttpPost("{id:int}/read")]
    public async Task<IActionResult> MarkAsRead(int id)
    {
        await _service.MarkAsReadAsync(id, User.GetUserId());
        return NoContent();
    }

    [HttpPost("read-all")]
    public async Task<ActionResult<object>> MarkAllAsRead()
        => Ok(new { updated = await _service.MarkAllAsReadAsync(User.GetUserId()) });
}