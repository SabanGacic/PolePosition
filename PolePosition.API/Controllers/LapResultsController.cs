using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize]
public class LapResultsController : ControllerBase
{
    private readonly ILapResultService _service;

    public LapResultsController(ILapResultService service)
    {
        _service = service;
    }

    private bool IsAdmin => User.IsInRole(Roles.Admin);
    private bool CanManage => IsAdmin || User.IsInRole("Instructor");

    [HttpGet]
    public async Task<ActionResult<PagedResult<LapResultDto>>> Get([FromQuery] LapResultSearchQuery query)
        => Ok(await _service.GetAsync(query, User.GetUserId(), CanManage));

    [HttpGet("my/stats")]
    public async Task<ActionResult<MyStatsDto>> GetMyStats()
        => Ok(await _service.GetMyStatsAsync(User.GetUserId()));

    [HttpGet("{id:int}")]
    public async Task<ActionResult<LapResultDto>> GetById(int id)
        => Ok(await _service.GetByIdAsync(id, User.GetUserId(), CanManage));

    [HttpPost]
    [Authorize(Roles = "Admin,Instructor")]
    public async Task<ActionResult<LapResultDto>> Create(LapResultCreateDto dto)
    {
        var created = await _service.CreateAsync(dto, User.GetUserId(), IsAdmin);
        return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
    }

    [HttpPut("{id:int}")]
    [Authorize(Roles = "Admin,Instructor")]
    public async Task<ActionResult<LapResultDto>> Update(int id, LapResultUpdateDto dto)
        => Ok(await _service.UpdateAsync(id, dto, User.GetUserId(), IsAdmin));

    [HttpDelete("{id:int}")]
    [Authorize(Roles = "Admin,Instructor")]
    public async Task<IActionResult> Delete(int id)
    {
        await _service.DeleteAsync(id, User.GetUserId(), IsAdmin);
        return NoContent();
    }
}