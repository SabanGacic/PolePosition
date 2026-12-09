using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using DotNetEnv;
using PolePosition.Contracts;
using PolePosition.Worker;
using PolePosition.Worker.Smtp;

// Load the shared .env locally; inside Docker the variables come from env_file
var envPath = Path.Combine(Directory.GetCurrentDirectory(), "..", ".env");
if (File.Exists(envPath))
{
    Env.Load(envPath);
}

var builder = Host.CreateApplicationBuilder(args);

builder.Services.AddSingleton(RabbitMqSettings.FromEnvironment());
builder.Services.AddSingleton(SmtpSettings.FromEnvironment());
builder.Services.AddSingleton<IEmailSender, SmtpEmailSender>();
builder.Services.AddHostedService<EmailConsumerWorker>();

await builder.Build().RunAsync();