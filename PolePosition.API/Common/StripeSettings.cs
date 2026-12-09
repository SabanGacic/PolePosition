namespace PolePosition.API.Common;

public class StripeSettings
{
    public string SecretKey { get; init; } = string.Empty;
    public string PublishableKey { get; init; } = string.Empty;
    public string WebhookSecret { get; init; } = string.Empty;
    public string Currency { get; init; } = "eur";

    public static StripeSettings FromEnvironment() => new()
    {
        SecretKey = Require("STRIPE_SECRET_KEY"),
        PublishableKey = Require("STRIPE_PUBLISHABLE_KEY"),
        WebhookSecret = Require("STRIPE_WEBHOOK_SECRET"),
        Currency = (Environment.GetEnvironmentVariable("STRIPE_CURRENCY") ?? "eur").ToLowerInvariant()
    };

    private static string Require(string name) =>
        Environment.GetEnvironmentVariable(name)
        ?? throw new InvalidOperationException($"Nedostaje varijabla okruženja {name}.");
}