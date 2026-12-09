using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class SessionsController : ControllerBase
{
    private readonly ISessionService _service;

    public SessionsController(ISessionService service)
    {
        _service = service;
    }

    [HttpGet]
    public async Task<ActionResult<PagedResult<SessionDto>>> Get([FromQuery] SessionSearchQuery query)
        => Ok(await _service.GetAsync(query));

    [HttpGet("{id:int}")]
    public async Task<ActionResult<SessionDto>> GetById(int id)
        => Ok(await _service.GetByIdAsync(id));

    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<SessionDto>> Create(SessionUpsertDto dto)
    {
        var created = await _service.CreateAsync(dto);
        return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
    }

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<SessionDto>> Update(int id, SessionUpsertDto dto)
        => Ok(await _service.UpdateAsync(id, dto));

    [HttpPost("{id:int}/confirm")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<SessionDto>> Confirm(int id)
        => Ok(await _service.ConfirmAsync(id));

    [HttpPost("{id:int}/complete")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<SessionDto>> Complete(int id)
        => Ok(await _service.CompleteAsync(id));

    [HttpPost("{id:int}/cancel")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<SessionDto>> Cancel(int id)
        => Ok(await _service.CancelAsync(id));

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id)
    {
        await _service.DeleteAsync(id);
        return NoContent();
    }
}