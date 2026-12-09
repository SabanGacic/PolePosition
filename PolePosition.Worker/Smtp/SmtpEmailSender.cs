using MailKit.Net.Smtp;
using MimeKit;
using PolePosition.Contracts;

namespace PolePosition.Worker.Smtp;

public sealed class SmtpEmailSender : IEmailSender
{
    private const string SenderName = "PolePosition";

    private readonly SmtpSettings _settings;

    public SmtpEmailSender(SmtpSettings settings)
    {
        _settings = settings;
    }

    public async Task SendAsync(EmailNotificationMessage message, CancellationToken cancellationToken)
    {
        var email = new MimeMessage();
        email.From.Add(new MailboxAddress(SenderName, _settings.Username));
        email.To.Add(new MailboxAddress(message.ToName, message.ToEmail));
        email.Subject = message.Subject;
        email.Body = new TextPart("plain")
        {
            Text = $"Pozdrav {message.ToName},\n\n{message.Body}\n\nPolePosition"
        };

        using var client = new SmtpClient();
        await client.ConnectAsync(_settings.Host, _settings.Port, _settings.SocketOptions, cancellationToken);
        await client.AuthenticateAsync(_settings.Username, _settings.Password, cancellationToken);
        await client.SendAsync(email, cancellationToken);
        await client.DisconnectAsync(true, cancellationToken);
    }
}