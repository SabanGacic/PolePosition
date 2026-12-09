using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.Common;
using PolePosition.API.Services;

namespace PolePosition.API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize(Roles = Roles.Admin)]
public class ReportsController : ControllerBase
{
    private readonly IReportService _service;

    public ReportsController(IReportService service)
    {
        _service = service;
    }

    [HttpGet("revenue")]
    public async Task<IActionResult> Revenue([FromQuery] DateTime from, [FromQuery] DateTime to)
    {
        var pdf = await _service.BuildRevenueReportAsync(from, to);
        return File(pdf, "application/pdf", $"prihod_{from:yyyyMMdd}_{to:yyyyMMdd}.pdf");
    }

    [HttpGet("best-laps")]
    public async Task<IActionResult> BestLaps(
        [FromQuery] int? trackId, [FromQuery] DateTime? from, [FromQuery] DateTime? to)
    {
        var pdf = await _service.BuildBestLapsReportAsync(trackId, from, to);
        return File(pdf, "application/pdf", "najbolja_vremena.pdf");
    }
}