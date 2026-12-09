using PolePosition.Contracts;

namespace PolePosition.Worker.Smtp;

public interface IEmailSender
{
    Task SendAsync(EmailNotificationMessage message, CancellationToken cancellationToken);
}