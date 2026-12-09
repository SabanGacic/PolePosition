using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize(Roles = "Admin,Driver")]
public class ReservationsController : ControllerBase
{
    private readonly IReservationService _service;

    public ReservationsController(IReservationService service)
    {
        _service = service;
    }

    private string UserId =>
        User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier)
        ?? throw new UnauthorizedException("Korisnik nije prepoznat.");

    private bool IsAdmin => User.IsInRole(Roles.Admin);

    [HttpGet]
    public async Task<ActionResult<PagedResult<ReservationDto>>> Get([FromQuery] ReservationSearchQuery query)
        => Ok(await _service.GetAsync(query, UserId, IsAdmin));

    [HttpGet("{id:int}")]
    public async Task<ActionResult<ReservationDto>> GetById(int id)
        => Ok(await _service.GetByIdAsync(id, UserId, IsAdmin));

    [HttpPost]
    public async Task<ActionResult<ReservationDto>> Create(ReservationCreateDto dto)
    {
        var created = await _service.CreateAsync(dto, UserId, IsAdmin);
        return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
    }

    [HttpPost("{id:int}/approve")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<ReservationDto>> Approve(int id)
        => Ok(await _service.ApproveAsync(id, UserId));

    [HttpPost("{id:int}/reject")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<ReservationDto>> Reject(int id, ReservationRejectDto dto)
        => Ok(await _service.RejectAsync(id, dto, UserId));

    [HttpPost("{id:int}/cancel")]
    public async Task<ActionResult<ReservationDto>> Cancel(int id)
        => Ok(await _service.CancelAsync(id, UserId, IsAdmin));
}