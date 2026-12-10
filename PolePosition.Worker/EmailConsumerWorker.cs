using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using System.Text.Json;
using PolePosition.Contracts;
using PolePosition.Worker.Smtp;
using RabbitMQ.Client;
using RabbitMQ.Client.Events;


namespace PolePosition.Worker;


public sealed class EmailConsumerWorker : BackgroundService
{
    private static readonly TimeSpan[] RetryDelays =
    {
        TimeSpan.FromSeconds(1),
        TimeSpan.FromSeconds(2),
        TimeSpan.FromSeconds(4),
        TimeSpan.FromSeconds(8)
    };


    private static readonly TimeSpan ReconnectDelay = TimeSpan.FromSeconds(5);


    private readonly RabbitMqSettings _settings;
    private readonly IEmailSender _emailSender;
    private readonly ILogger<EmailConsumerWorker> _logger;


    public EmailConsumerWorker(RabbitMqSettings settings, IEmailSender emailSender, ILogger<EmailConsumerWorker> logger)
    {
        _settings = settings;
        _emailSender = emailSender;
        _logger = logger;
    }


    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                await ConsumeAsync(stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex,
                    "RabbitMQ veza prekinuta ili nije uspostavljena ({Host}:{Port}). Ponovni pokušaj za {Seconds} s.",
                    _settings.Host, _settings.Port, ReconnectDelay.TotalSeconds);


                await Task.Delay(ReconnectDelay, stoppingToken);
            }
        }
    }


    private async Task ConsumeAsync(CancellationToken cancellationToken)
    {
        await using var connection = await _settings.CreateConnectionFactory().CreateConnectionAsync(cancellationToken);
        await using var channel = await connection.CreateChannelAsync(cancellationToken: cancellationToken);


        await RabbitMqTopology.DeclareAsync(channel, cancellationToken);
        await channel.BasicQosAsync(0, 1, false, cancellationToken);


        var connectionClosed = new TaskCompletionSource();
        connection.ConnectionShutdownAsync += (_, _) =>
        {
            connectionClosed.TrySetResult();
            return Task.CompletedTask;
        };


        var consumer = new AsyncEventingBasicConsumer(channel);
        consumer.ReceivedAsync += (_, args) => HandleAsync(channel, args, cancellationToken);


        await channel.BasicConsumeAsync(RabbitMqTopology.EmailQueue, false, consumer, cancellationToken);
        _logger.LogInformation("Worker sluša red {Queue}.", RabbitMqTopology.EmailQueue);


        using var registration = cancellationToken.Register(() => connectionClosed.TrySetResult());
        await connectionClosed.Task;


        cancellationToken.ThrowIfCancellationRequested();
        throw new InvalidOperationException("RabbitMQ konekcija je zatvorena.");
    }


    private async Task HandleAsync(IChannel channel, BasicDeliverEventArgs args, CancellationToken cancellationToken)
    {
        EmailNotificationMessage? message;


        try
        {
            message = JsonSerializer.Deserialize<EmailNotificationMessage>(args.Body.Span);
        }
        catch (JsonException ex)
        {
            _logger.LogError(ex, "Poruka nije valjan JSON i šalje se u dead-letter red.");
            await channel.BasicNackAsync(args.DeliveryTag, false, false, cancellationToken);
            return;
        }


        if (message == null)
        {
            _logger.LogError("Poruka je prazna i šalje se u dead-letter red.");
            await channel.BasicNackAsync(args.DeliveryTag, false, false, cancellationToken);
            return;
        }


        for (var attempt = 0; ; attempt++)
        {
            try
            {
                await _emailSender.SendAsync(message, cancellationToken);
                await channel.BasicAckAsync(args.DeliveryTag, false, cancellationToken);


                _logger.LogInformation("E-mail poslan na {Email} (NotificationId={NotificationId}).",
                    message.ToEmail, message.NotificationId);
                return;
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                if (attempt >= RetryDelays.Length)
                {
                    _logger.LogError(ex,
                        "Slanje e-maila nije uspjelo nakon {Attempts} pokušaja (NotificationId={NotificationId}, Email={Email}). Poruka ide u dead-letter red.",
                        attempt + 1, message.NotificationId, message.ToEmail);


                    await channel.BasicNackAsync(args.DeliveryTag, false, false, cancellationToken);
                    return;
                }


                _logger.LogWarning(ex,
                    "Slanje e-maila nije uspjelo (pokušaj {Attempt}, NotificationId={NotificationId}). Ponovo za {Seconds} s.",
                    attempt + 1, message.NotificationId, RetryDelays[attempt].TotalSeconds);


                await Task.Delay(RetryDelays[attempt], cancellationToken);
            }
        }
    }
}