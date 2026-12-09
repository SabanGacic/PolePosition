using System.Globalization;
using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Models;
using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;

namespace PolePosition.API.Services;

public interface IReportService
{
    Task<byte[]> BuildRevenueReportAsync(DateTime from, DateTime to);
    Task<byte[]> BuildBestLapsReportAsync(int? trackId, DateTime? from, DateTime? to);
}

public class ReportService : IReportService
{
    private const string Currency = "KM";
    private const int TopPerTrack = 10;

    private readonly ApplicationDbContext _context;

    static ReportService()
    {
        QuestPDF.Settings.License = LicenseType.Community;
    }

    public ReportService(ApplicationDbContext context)
    {
        _context = context;
    }

    public async Task<byte[]> BuildRevenueReportAsync(DateTime from, DateTime to)
    {
        if (from.Date > to.Date)
            throw new BusinessException("Početni datum ne može biti poslije krajnjeg datuma.");

        var end = to.Date.AddDays(1);

        var rows = (await _context.Payments.AsNoTracking()
                .Where(p => (p.Status == PaymentStatus.Completed || p.Status == PaymentStatus.Refunded)
                            && p.CreatedAt >= from.Date && p.CreatedAt < end)
                .GroupBy(p => p.Reservation!.Session!.SessionType!.Name)
                .Select(g => new RevenueRowDto
                {
                    SessionTypeName = g.Key,
                    PaymentsCount = g.Count(),
                    Gross = g.Sum(p => p.Amount),
                    Refunded = g.Sum(p => p.RefundedAmount ?? 0m)
                })
                .ToListAsync())
            .OrderByDescending(r => r.Net)
            .ToList();

        var subtitle = $"Period: {from:dd.MM.yyyy} - {to:dd.MM.yyyy}";

        return Document.Create(doc => doc.Page(page =>
        {
            SetupPage(page, "Izvještaj o prihodu po tipu sesije", subtitle);

            page.Content().PaddingVertical(15).Column(col =>
            {
                if (rows.Count == 0)
                {
                    col.Item().Text("Nema podataka za odabrani period.");
                    return;
                }

                col.Item().Table(table =>
                {
                    table.ColumnsDefinition(c =>
                    {
                        c.RelativeColumn(3);
                        c.RelativeColumn(1.5f);
                        c.RelativeColumn(2);
                        c.RelativeColumn(2);
                        c.RelativeColumn(2);
                    });

                    table.Header(h =>
                    {
                        h.Cell().Element(HeaderCell).Text("Tip sesije");
                        h.Cell().Element(HeaderCell).AlignRight().Text("Plaćanja");
                        h.Cell().Element(HeaderCell).AlignRight().Text($"Bruto ({Currency})");
                        h.Cell().Element(HeaderCell).AlignRight().Text($"Povrat ({Currency})");
                        h.Cell().Element(HeaderCell).AlignRight().Text($"Neto ({Currency})");
                    });

                    foreach (var r in rows)
                    {
                        table.Cell().Element(BodyCell).Text(r.SessionTypeName);
                        table.Cell().Element(BodyCell).AlignRight().Text(r.PaymentsCount.ToString());
                        table.Cell().Element(BodyCell).AlignRight().Text(Money(r.Gross));
                        table.Cell().Element(BodyCell).AlignRight().Text(Money(r.Refunded));
                        table.Cell().Element(BodyCell).AlignRight().Text(Money(r.Net));
                    }

                    table.Cell().Element(TotalCell).Text("Ukupno");
                    table.Cell().Element(TotalCell).AlignRight().Text(rows.Sum(r => r.PaymentsCount).ToString());
                    table.Cell().Element(TotalCell).AlignRight().Text(Money(rows.Sum(r => r.Gross)));
                    table.Cell().Element(TotalCell).AlignRight().Text(Money(rows.Sum(r => r.Refunded)));
                    table.Cell().Element(TotalCell).AlignRight().Text(Money(rows.Sum(r => r.Net)));
                });
            });
        })).GeneratePdf();
    }

    public async Task<byte[]> BuildBestLapsReportAsync(int? trackId, DateTime? from, DateTime? to)
    {
        if (from.HasValue && to.HasValue && from.Value.Date > to.Value.Date)
            throw new BusinessException("Početni datum ne može biti poslije krajnjeg datuma.");

        var query = _context.LapResults.AsNoTracking().AsQueryable();

        if (trackId.HasValue)
            query = query.Where(l => l.Session!.TrackId == trackId.Value);
        if (from.HasValue)
            query = query.Where(l => l.Session!.StartTime >= from.Value.Date);
        if (to.HasValue)
            query = query.Where(l => l.Session!.StartTime < to.Value.Date.AddDays(1));

        var laps = await query
            .Select(l => new
            {
                TrackName = l.Session!.Track!.Name,
                Driver = l.Driver!.FirstName + " " + l.Driver.LastName,
                l.LapTime,
                Date = l.Session.StartTime
            })
            .ToListAsync();

        var byTrack = laps
            .GroupBy(l => l.TrackName)
            .OrderBy(g => g.Key)
            .Select(g => new
            {
                Track = g.Key,
                Best = g.GroupBy(x => x.Driver)
                    .Select(d => d.OrderBy(x => x.LapTime).First())
                    .OrderBy(x => x.LapTime)
                    .Take(TopPerTrack)
                    .ToList()
            })
            .ToList();

        var subtitle = from.HasValue || to.HasValue
            ? $"Period: {(from.HasValue ? from.Value.ToString("dd.MM.yyyy") : "početak")} - {(to.HasValue ? to.Value.ToString("dd.MM.yyyy") : "danas")}"
            : "Period: sva vremena";

        return Document.Create(doc => doc.Page(page =>
        {
            SetupPage(page, "Najbolja vremena krugova po stazi", subtitle);

            page.Content().PaddingVertical(15).Column(col =>
            {
                col.Spacing(18);

                if (byTrack.Count == 0)
                {
                    col.Item().Text("Nema podataka za odabrane filtere.");
                    return;
                }

                foreach (var track in byTrack)
                {
                    col.Item().Column(inner =>
                    {
                        inner.Item().PaddingBottom(5).Text(track.Track).FontSize(14).SemiBold();

                        inner.Item().Table(table =>
                        {
                            table.ColumnsDefinition(c =>
                            {
                                c.ConstantColumn(40);
                                c.RelativeColumn(3);
                                c.RelativeColumn(2);
                                c.RelativeColumn(2);
                            });

                            table.Header(h =>
                            {
                                h.Cell().Element(HeaderCell).Text("#");
                                h.Cell().Element(HeaderCell).Text("Vozač");
                                h.Cell().Element(HeaderCell).AlignRight().Text("Najbolji krug");
                                h.Cell().Element(HeaderCell).AlignRight().Text("Datum");
                            });

                            var rank = 1;
                            foreach (var lap in track.Best)
                            {
                                table.Cell().Element(BodyCell).Text(rank++.ToString());
                                table.Cell().Element(BodyCell).Text(lap.Driver);
                                table.Cell().Element(BodyCell).AlignRight().Text(lap.LapTime.ToString(@"mm\:ss\.fff"));
                                table.Cell().Element(BodyCell).AlignRight().Text(lap.Date.ToString("dd.MM.yyyy"));
                            }
                        });
                    });
                }
            });
        })).GeneratePdf();
    }

    private static void SetupPage(PageDescriptor page, string title, string subtitle)
    {
        page.Size(PageSizes.A4);
        page.Margin(35);
        page.DefaultTextStyle(x => x.FontSize(10));

        page.Header().Column(col =>
        {
            col.Item().Text("PolePosition").FontSize(10).FontColor(Colors.Grey.Darken1);
            col.Item().Text(title).FontSize(18).SemiBold();
            col.Item().Text(subtitle).FontColor(Colors.Grey.Darken1);
            col.Item().Text($"Generisano: {DateTime.Now:dd.MM.yyyy HH:mm}").FontSize(8).FontColor(Colors.Grey.Medium);
        });

        page.Footer().AlignCenter().Text(t =>
        {
            t.Span("Stranica ");
            t.CurrentPageNumber();
            t.Span(" / ");
            t.TotalPages();
        });
    }

    private static string Money(decimal value) => value.ToString("N2", CultureInfo.InvariantCulture);

    private static IContainer HeaderCell(IContainer c) =>
        c.Background(Colors.Grey.Lighten3).Padding(5).DefaultTextStyle(x => x.SemiBold());

    private static IContainer BodyCell(IContainer c) =>
        c.BorderBottom(1).BorderColor(Colors.Grey.Lighten2).Padding(5);

    private static IContainer TotalCell(IContainer c) =>
        c.Background(Colors.Grey.Lighten4).Padding(5).DefaultTextStyle(x => x.SemiBold());
}