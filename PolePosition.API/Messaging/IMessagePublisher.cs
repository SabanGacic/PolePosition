using PolePosition.Contracts;

namespace PolePosition.API.Messaging;

public interface IMessagePublisher
{
    Task PublishEmailAsync(EmailNotificationMessage message, CancellationToken cancellationToken = default);
}