using RabbitMQ.Client;

namespace PolePosition.Contracts;

public sealed record RabbitMqSettings(string Host, int Port, string User, string Password)
{
    public static RabbitMqSettings FromEnvironment() => new(
        Require("RABBITMQ_HOST"),
        int.Parse(Require("RABBITMQ_PORT")),
        Require("RABBITMQ_USER"),
        Require("RABBITMQ_PASSWORD"));

    // Reconnecting is handled by the applications themselves, so automatic recovery is off
    public ConnectionFactory CreateConnectionFactory() => new()
    {
        HostName = Host,
        Port = Port,
        UserName = User,
        Password = Password,
        AutomaticRecoveryEnabled = false
    };

    private static string Require(string name)
        => Environment.GetEnvironmentVariable(name)
           ?? throw new InvalidOperationException($"Nedostaje varijabla okruženja {name}.");
}