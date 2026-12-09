using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class PaymentsController : ControllerBase
{
    private readonly IPaymentService _payments;

    public PaymentsController(IPaymentService payments)
    {
        _payments = payments;
    }

    private string UserId =>
        User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier)
        ?? throw new UnauthorizedException("Korisnik nije prepoznat.");

    [HttpPost("create-intent/{reservationId:int}")]
    [Authorize(Roles = Roles.Driver)]
    public async Task<ActionResult<PaymentIntentDto>> CreateIntent(int reservationId)
        => Ok(await _payments.CreateIntentAsync(reservationId, UserId));

    [HttpPost("webhook")]
    [AllowAnonymous]
    public async Task<IActionResult> Webhook()
    {
        var payload = await new StreamReader(Request.Body).ReadToEndAsync();
        await _payments.HandleWebhookAsync(payload, Request.Headers["Stripe-Signature"].ToString());
        return Ok();
    }
}