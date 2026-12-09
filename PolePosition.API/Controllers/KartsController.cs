using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class KartsController : ControllerBase
{
    private readonly IKartService _kartService;

    public KartsController(IKartService kartService)
    {
        _kartService = kartService;
    }

    [HttpGet]
    public async Task<ActionResult<PagedResult<KartDto>>> Get([FromQuery] KartSearchQuery query)
        => Ok(await _kartService.GetAsync(query));

    [HttpGet("{id:int}")]
    public async Task<ActionResult<KartDto>> GetById(int id)
        => Ok(await _kartService.GetByIdAsync(id));

    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<KartDto>> Create(KartUpsertDto dto)
    {
        var created = await _kartService.CreateAsync(dto);
        return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
    }

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<KartDto>> Update(int id, KartUpsertDto dto)
        => Ok(await _kartService.UpdateAsync(id, dto));

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id)
    {
        await _kartService.DeleteAsync(id);
        return NoContent();
    }
}