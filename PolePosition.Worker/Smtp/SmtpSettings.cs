using MailKit.Security;

namespace PolePosition.Worker.Smtp;

public sealed record SmtpSettings(string Host, int Port, string Username, string Password, bool UseSsl)
{
    public SecureSocketOptions SocketOptions => !UseSsl
        ? SecureSocketOptions.None
        : Port == 465 ? SecureSocketOptions.SslOnConnect : SecureSocketOptions.StartTls;

    public static SmtpSettings FromEnvironment() => new(
        Require("SMTP_HOST"),
        int.Parse(Require("SMTP_PORT")),
        Require("SMTP_USERNAME"),
        Require("SMTP_PASSWORD"),
        bool.Parse(Require("SMTP_USE_SSL")));

    private static string Require(string name)
        => Environment.GetEnvironmentVariable(name)
           ?? throw new InvalidOperationException($"Nedostaje varijabla okruženja {name}.");
}