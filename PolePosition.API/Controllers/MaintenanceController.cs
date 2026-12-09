using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.DTOs;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize(Roles = Roles.Admin)]
public class MaintenanceController : ControllerBase
{
    private readonly IMaintenanceService _service;

    public MaintenanceController(IMaintenanceService service)
    {
        _service = service;
    }

    [HttpGet]
    public async Task<ActionResult<PagedResult<MaintenanceDto>>> Get([FromQuery] MaintenanceSearchQuery query)
        => Ok(await _service.GetAsync(query));

    [HttpGet("{id:int}")]
    public async Task<ActionResult<MaintenanceDto>> GetById(int id)
        => Ok(await _service.GetByIdAsync(id));

    [HttpPost]
    public async Task<ActionResult<MaintenanceDto>> Create(MaintenanceCreateDto dto)
    {
        var created = await _service.CreateAsync(dto);
        return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
    }

    [HttpPut("{id:int}")]
    public async Task<ActionResult<MaintenanceDto>> Update(int id, MaintenanceUpdateDto dto)
        => Ok(await _service.UpdateAsync(id, dto));

    [HttpPost("{id:int}/complete")]
    public async Task<ActionResult<MaintenanceDto>> Complete(int id)
        => Ok(await _service.CompleteAsync(id));

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id)
    {
        await _service.DeleteAsync(id);
        return NoContent();
    }
}