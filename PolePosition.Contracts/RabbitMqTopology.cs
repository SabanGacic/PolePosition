using RabbitMQ.Client;

namespace PolePosition.Contracts;

public static class RabbitMqTopology
{
    public const string EmailQueue = "poleposition.email";
    public const string EmailDeadLetterQueue = "poleposition.email.dead";

    // Both the API and the worker call this, so the queue arguments always match
    public static async Task DeclareAsync(IChannel channel, CancellationToken cancellationToken = default)
    {
        await channel.QueueDeclareAsync(
            queue: EmailDeadLetterQueue,
            durable: true,
            exclusive: false,
            autoDelete: false,
            arguments: null,
            cancellationToken: cancellationToken);

        var arguments = new Dictionary<string, object?>
        {
            ["x-dead-letter-exchange"] = string.Empty,
            ["x-dead-letter-routing-key"] = EmailDeadLetterQueue
        };

        await channel.QueueDeclareAsync(
            queue: EmailQueue,
            durable: true,
            exclusive: false,
            autoDelete: false,
            arguments: arguments,
            cancellationToken: cancellationToken);
    }
}