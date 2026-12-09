namespace PolePosition.Contracts;

public sealed record EmailNotificationMessage(
    int NotificationId,
    string ToEmail,
    string ToName,
    string Subject,
    string Body,
    DateTime CreatedAtUtc);