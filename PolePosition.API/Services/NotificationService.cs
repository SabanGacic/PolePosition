using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;

namespace PolePosition.API.Services;

public interface INotificationService
{
    Task<PagedResult<NotificationDto>> GetAsync(NotificationSearchQuery query, string userId);
    Task<int> GetUnreadCountAsync(string userId);
    Task MarkAsReadAsync(int id, string userId);
    Task<int> MarkAllAsReadAsync(string userId);
}

public class NotificationService : INotificationService
{
    private readonly ApplicationDbContext _context;

    public NotificationService(ApplicationDbContext context)
    {
        _context = context;
    }

    public async Task<PagedResult<NotificationDto>> GetAsync(NotificationSearchQuery query, string userId)
    {
        var notifications = _context.Notifications.AsNoTracking().Where(n => n.UserId == userId);

        if (query.IsRead.HasValue)
            notifications = notifications.Where(n => n.IsRead == query.IsRead.Value);

        var totalCount = await notifications.CountAsync();

        var items = await notifications
            .OrderByDescending(n => n.CreatedAt)
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .Select(n => new NotificationDto
            {
                Id = n.Id,
                Title = n.Title,
                Text = n.Text,
                IsRead = n.IsRead,
                CreatedAt = n.CreatedAt
            })
            .ToListAsync();

        return new PagedResult<NotificationDto>
        {
            Items = items,
            TotalCount = totalCount,
            Page = query.Page,
            PageSize = query.PageSize
        };
    }

    public Task<int> GetUnreadCountAsync(string userId)
        => _context.Notifications.CountAsync(n => n.UserId == userId && !n.IsRead);

    public async Task MarkAsReadAsync(int id, string userId)
    {
        var notification = await _context.Notifications
            .FirstOrDefaultAsync(n => n.Id == id && n.UserId == userId)
            ?? throw new NotFoundException("Obavijest nije pronađena.");

        notification.IsRead = true;
        await _context.SaveChangesAsync();
    }

    public async Task<int> MarkAllAsReadAsync(string userId)
    {
        var unread = await _context.Notifications
            .Where(n => n.UserId == userId && !n.IsRead)
            .ToListAsync();

        foreach (var notification in unread)
            notification.IsRead = true;

        await _context.SaveChangesAsync();
        return unread.Count;
    }
}