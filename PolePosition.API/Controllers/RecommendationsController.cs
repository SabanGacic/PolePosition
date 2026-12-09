using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize(Roles = Roles.Driver)]
public class RecommendationsController : ControllerBase
{
    private readonly IRecommendationService _service;

    public RecommendationsController(IRecommendationService service)
    {
        _service = service;
    }

    private string UserId =>
        User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier)
        ?? throw new UnauthorizedException("Korisnik nije prepoznat.");

    [HttpGet]
    public async Task<ActionResult<List<RecommendationDto>>> Get([FromQuery] int trackId)
        => Ok(await _service.GetAsync(UserId, trackId));
}