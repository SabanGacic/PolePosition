using System.Runtime.CompilerServices;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using PolePosition.API.Models;
using PolePosition.Contracts;

namespace PolePosition.API.Messaging;

public sealed class NotificationPublishInterceptor : SaveChangesInterceptor
{
    private readonly IMessagePublisher _publisher;
    private readonly ILogger<NotificationPublishInterceptor> _logger;
    private readonly ConditionalWeakTable<DbContext, List<Notification>> _pending = new();

    public NotificationPublishInterceptor(IMessagePublisher publisher, ILogger<NotificationPublishInterceptor> logger)
    {
        _publisher = publisher;
        _logger = logger;
    }

    public override ValueTask<InterceptionResult<int>> SavingChangesAsync(
        DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default)
    {
        if (eventData.Context is { } context)
        {
            var added = context.ChangeTracker.Entries<Notification>()
                .Where(e => e.State == EntityState.Added)
                .Select(e => e.Entity)
                .ToList();

            if (added.Count > 0)
                _pending.AddOrUpdate(context, added);
        }

        return base.SavingChangesAsync(eventData, result, cancellationToken);
    }

    public override async ValueTask<int> SavedChangesAsync(
        SaveChangesCompletedEventData eventData, int result, CancellationToken cancellationToken = default)
    {
        if (eventData.Context is { } context && _pending.TryGetValue(context, out var notifications))
        {
            _pending.Remove(context);
            await PublishAsync(context, notifications, cancellationToken);
        }

        return await base.SavedChangesAsync(eventData, result, cancellationToken);
    }

    public override Task SaveChangesFailedAsync(
        DbContextErrorEventData eventData, CancellationToken cancellationToken = default)
    {
        if (eventData.Context is { } context)
            _pending.Remove(context);

        return base.SaveChangesFailedAsync(eventData, cancellationToken);
    }

    private async Task PublishAsync(DbContext context, List<Notification> notifications, CancellationToken cancellationToken)
    {
        try
        {
            var userIds = notifications.Select(n => n.UserId).Distinct().ToList();

            var users = await context.Set<ApplicationUser>().AsNoTracking()
                .Where(u => userIds.Contains(u.Id))
                .Select(u => new { u.Id, u.Email, u.FirstName })
                .ToListAsync(cancellationToken);

            foreach (var notification in notifications)
            {
                var user = users.FirstOrDefault(u => u.Id == notification.UserId);
                if (user?.Email == null)
                {
                    _logger.LogWarning("Notifikacija {NotificationId} nema primaoca s e-mail adresom.", notification.Id);
                    continue;
                }

                await _publisher.PublishEmailAsync(new EmailNotificationMessage(
                    notification.Id,
                    user.Email,
                    user.FirstName,
                    notification.Title,
                    notification.Text,
                    notification.CreatedAt), cancellationToken);
            }
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Priprema e-mail poruka za {Count} notifikacija nije uspjela.", notifications.Count);
        }
    }
}