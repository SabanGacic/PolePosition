using System.Text.Json;
using PolePosition.Contracts;
using RabbitMQ.Client;

namespace PolePosition.API.Messaging;

public sealed class RabbitMqPublisher : IMessagePublisher, IAsyncDisposable
{
    private readonly RabbitMqSettings _settings;
    private readonly ILogger<RabbitMqPublisher> _logger;
    private readonly SemaphoreSlim _connectionLock = new(1, 1);
    private IConnection? _connection;

    public RabbitMqPublisher(RabbitMqSettings settings, ILogger<RabbitMqPublisher> logger)
    {
        _settings = settings;
        _logger = logger;
    }

    public async Task PublishEmailAsync(EmailNotificationMessage message, CancellationToken cancellationToken = default)
    {
        try
        {
            var connection = await GetConnectionAsync(cancellationToken);
            await using var channel = await connection.CreateChannelAsync(cancellationToken: cancellationToken);
            await RabbitMqTopology.DeclareAsync(channel, cancellationToken);

            var body = JsonSerializer.SerializeToUtf8Bytes(message);
            var properties = new BasicProperties
            {
                Persistent = true,
                ContentType = "application/json"
            };

            await channel.BasicPublishAsync(
                exchange: string.Empty,
                routingKey: RabbitMqTopology.EmailQueue,
                mandatory: false,
                basicProperties: properties,
                body: body,
                cancellationToken: cancellationToken);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex,
                "Slanje poruke na RabbitMQ nije uspjelo (NotificationId={NotificationId}, Host={Host}:{Port}).",
                message.NotificationId, _settings.Host, _settings.Port);
        }
    }

    private async Task<IConnection> GetConnectionAsync(CancellationToken cancellationToken)
    {
        await _connectionLock.WaitAsync(cancellationToken);
        try
        {
            if (_connection is { IsOpen: true })
                return _connection;

            if (_connection != null)
                await _connection.DisposeAsync();

            _connection = await _settings.CreateConnectionFactory()
                .CreateConnectionAsync(cancellationToken);

            _logger.LogInformation("RabbitMQ konekcija uspostavljena ({Host}:{Port}).", _settings.Host, _settings.Port);
            return _connection;
        }
        finally
        {
            _connectionLock.Release();
        }
    }

    public async ValueTask DisposeAsync()
    {
        if (_connection != null)
            await _connection.DisposeAsync();

        _connectionLock.Dispose();
    }
}