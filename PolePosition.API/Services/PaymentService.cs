using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;
using Stripe;

namespace PolePosition.API.Services;

public interface IPaymentService
{
    Task<PaymentIntentDto> CreateIntentAsync(int reservationId, string userId);
    Task HandleWebhookAsync(string payload, string signature);
    Task<decimal?> RefundIfPaidAsync(int reservationId);
}

public class PaymentService : IPaymentService
{
    private readonly ApplicationDbContext _context;
    private readonly StripeSettings _settings;
    private readonly ILogger<PaymentService> _logger;
    private readonly PaymentIntentService _intents;
    private readonly RefundService _refunds;

    public PaymentService(ApplicationDbContext context, StripeSettings settings,
        IStripeClient client, ILogger<PaymentService> logger)
    {
        _context = context;
        _settings = settings;
        _logger = logger;
        _intents = new PaymentIntentService(client);
        _refunds = new RefundService(client);
    }

    public async Task<PaymentIntentDto> CreateIntentAsync(int reservationId, string userId)
    {
        var reservation = await _context.Reservations.Include(r => r.Session)
            .FirstOrDefaultAsync(r => r.Id == reservationId && r.DriverId == userId)
            ?? throw new NotFoundException("Rezervacija nije pronađena.");

        if (reservation.Status != ReservationStatus.Confirmed)
            throw new BusinessException("Plaćanje je moguće samo za potvrđenu rezervaciju.");

        if (reservation.Session!.StartTime <= DateTime.UtcNow)
            throw new BusinessException("Termin je već počeo.");

        var existing = await _context.Payments
            .Where(p => p.ReservationId == reservationId &&
                        (p.Status == PaymentStatus.Pending || p.Status == PaymentStatus.Completed))
            .OrderByDescending(p => p.CreatedAt)
            .FirstOrDefaultAsync();

        if (existing?.Status == PaymentStatus.Completed)
            throw new BusinessException("Rezervacija je već plaćena.");

        if (existing != null)
        {
            var current = await _intents.GetAsync(existing.StripePaymentIntentId);

            if (current.Status == "succeeded")
                throw new BusinessException("Plaćanje je u obradi. Pokušajte ponovo za nekoliko sekundi.");

            if (current.Status != "canceled")
                return ToDto(existing, current.ClientSecret);

            existing.Status = PaymentStatus.Failed;
        }

        var amount = reservation.TotalPrice;
        var intent = await _intents.CreateAsync(new PaymentIntentCreateOptions
        {
            Amount = (long)Math.Round(amount * 100, MidpointRounding.AwayFromZero),
            Currency = _settings.Currency,
            AutomaticPaymentMethods = new PaymentIntentAutomaticPaymentMethodsOptions { Enabled = true },
            Metadata = new Dictionary<string, string> { ["reservationId"] = reservationId.ToString() }
        });

        var payment = new Payment
        {
            ReservationId = reservationId,
            Amount = amount,
            StripePaymentIntentId = intent.Id,
            Status = PaymentStatus.Pending
        };
        _context.Payments.Add(payment);
        await _context.SaveChangesAsync();

        return ToDto(payment, intent.ClientSecret);
    }

    public async Task HandleWebhookAsync(string payload, string signature)
    {
        Event stripeEvent;
        try
        {
            stripeEvent = EventUtility.ConstructEvent(payload, signature, _settings.WebhookSecret,
                throwOnApiVersionMismatch: false);
        }
        catch (StripeException ex)
        {
            _logger.LogWarning(ex, "Neispravan potpis Stripe webhooka.");
            throw new BusinessException("Neispravan potpis webhooka.");
        }

        if (stripeEvent.Data.Object is not PaymentIntent intent)
            return;

        var payment = await _context.Payments
            .Include(p => p.Reservation)
            .FirstOrDefaultAsync(p => p.StripePaymentIntentId == intent.Id);

        if (payment == null)
        {
            _logger.LogWarning("Webhook {Type}: nepoznat PaymentIntent {Id}.", stripeEvent.Type, intent.Id);
            return;
        }

        if (stripeEvent.Type == EventTypes.PaymentIntentSucceeded)
        {
            if (payment.Status != PaymentStatus.Pending && payment.Status != PaymentStatus.Failed)
                return; // idempotentno

            payment.Status = PaymentStatus.Completed;
            AddNotification(payment.Reservation!.DriverId, "Plaćanje uspješno",
                $"Plaćanje rezervacije u iznosu {payment.Amount:0.00} {_settings.Currency.ToUpperInvariant()} je uspješno izvršeno.");
        }
        else if (stripeEvent.Type == EventTypes.PaymentIntentPaymentFailed)
        {
            if (payment.Status != PaymentStatus.Pending)
                return;

            payment.Status = PaymentStatus.Failed;
            AddNotification(payment.Reservation!.DriverId, "Plaćanje neuspješno",
                "Plaćanje nije uspjelo. Pokušajte ponovo.");
        }
        else
        {
            return;
        }

        await _context.SaveChangesAsync();
    }

    // Ne poziva SaveChanges: poziva ga ReservationService.CancelAsync u istoj transakciji.
    public async Task<decimal?> RefundIfPaidAsync(int reservationId)
    {
        var payments = await _context.Payments
            .Where(p => p.ReservationId == reservationId &&
                        (p.Status == PaymentStatus.Completed || p.Status == PaymentStatus.Pending))
            .ToListAsync();

        decimal? refunded = null;

        try
        {
            foreach (var payment in payments)
            {
                if (payment.Status == PaymentStatus.Pending)
                {
                    await _intents.CancelAsync(payment.StripePaymentIntentId);
                    payment.Status = PaymentStatus.Failed;
                    continue;
                }

                var refund = await _refunds.CreateAsync(
                    new RefundCreateOptions { PaymentIntent = payment.StripePaymentIntentId },
                    new RequestOptions { IdempotencyKey = $"refund-payment-{payment.Id}" });

                payment.Status = PaymentStatus.Refunded;
                payment.RefundedAmount = refund.Amount / 100m;
                payment.RefundedAt = DateTime.UtcNow;
                refunded = payment.RefundedAmount;
            }
        }
        catch (StripeException ex)
        {
            _logger.LogError(ex, "Stripe refund/cancel nije uspio za rezervaciju {ReservationId}.", reservationId);
            throw new BusinessException("Povrat sredstava trenutno nije moguć. Rezervacija nije otkazana, pokušajte ponovo.");
        }

        return refunded;
    }

    private PaymentIntentDto ToDto(Payment payment, string clientSecret) => new()
    {
        ReservationId = payment.ReservationId,
        Amount = payment.Amount,
        Currency = _settings.Currency,
        ClientSecret = clientSecret,
        PublishableKey = _settings.PublishableKey
    };

    private void AddNotification(string userId, string title, string text)
    {
        _context.Notifications.Add(new Notification { UserId = userId, Title = title, Text = text });
    }
}