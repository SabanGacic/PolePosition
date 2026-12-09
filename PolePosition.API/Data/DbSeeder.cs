using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Models;


namespace PolePosition.API.Data;


public static class DbSeeder
{
    // Documented in README.md as test credentials
    private const string TestPassword = "Test1234";


    public static async Task SeedAsync(IServiceProvider services)
    {
        using var scope = services.CreateScope();
        var context = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
        var userManager = scope.ServiceProvider.GetRequiredService<UserManager<ApplicationUser>>();


        await context.Database.MigrateAsync();


        await EnsureUserAsync(context, userManager, "desktop@poleposition.ba", "Desktop", "Admin", Roles.Admin);
        await EnsureUserAsync(context, userManager, "mobile@poleposition.ba", "Mobile", "Vozac", Roles.Driver);
        await EnsureUserAsync(context, userManager, "instruktor@poleposition.ba", "Instruktor", "Test", Roles.Instructor);


        await SeedDemoDataAsync(context, userManager);
    }


    private static async Task EnsureUserAsync(
        ApplicationDbContext context,
        UserManager<ApplicationUser> userManager,
        string email,
        string firstName,
        string lastName,
        string role)
    {
        if (await userManager.FindByEmailAsync(email) is not null)
        {
            return;
        }


        var user = new ApplicationUser
        {
            UserName = email,
            Email = email,
            EmailConfirmed = true,
            FirstName = firstName,
            LastName = lastName
        };


        // UserManager saves twice (user, then role), so both steps share one transaction
        await using var transaction = await context.Database.BeginTransactionAsync();


        var createResult = await userManager.CreateAsync(user, TestPassword);
        if (!createResult.Succeeded)
        {
            throw new InvalidOperationException(
                $"Seeding user {email} failed: {string.Join(", ", createResult.Errors.Select(e => e.Description))}");
        }


        await userManager.AddToRoleAsync(user, role);
        await transaction.CommitAsync();
    }


    private static async Task SeedDemoDataAsync(
        ApplicationDbContext context,
        UserManager<ApplicationUser> userManager)
    {
        if (await context.LapResults.AnyAsync())
        {
            return;
        }

        var track = await context.Tracks.FirstOrDefaultAsync();
        var kart = await context.Karts.FirstOrDefaultAsync();
        var types = await context.SessionTypes.ToListAsync();
        if (track is null || kart is null || types.Count == 0)
        {
            return;
        }

        // Remove orphan sessions left by an earlier failed seed run
        var orphans = await context.Sessions
            .Where(s => s.Status == SessionStatus.Completed
                        && s.Price == 50m
                        && !context.Reservations.Any(r => r.SessionId == s.Id)
                        && !context.LapResults.Any(l => l.SessionId == s.Id))
            .ToListAsync();
        if (orphans.Count > 0)
        {
            context.Sessions.RemoveRange(orphans);
            await context.SaveChangesAsync();
        }

        SessionType Pick(string name) => types.FirstOrDefault(t => t.Name == name) ?? types[0];

        await EnsureUserAsync(context, userManager, "brzi@poleposition.ba", "Brzi", "Vozac", Roles.Driver);
        await EnsureUserAsync(context, userManager, "srednji@poleposition.ba", "Srednji", "Vozac", Roles.Driver);
        await EnsureUserAsync(context, userManager, "ostali@poleposition.ba", "Ostali", "Vozac", Roles.Driver);

        var drivers = new List<(string Email, double BaseSeconds)>
        {
            ("mobile@poleposition.ba", 72.0),
            ("brzi@poleposition.ba", 61.0),
            ("srednji@poleposition.ba", 66.0),
            ("ostali@poleposition.ba", 68.0)
        };

        var sessionTypes = new[]
        {
            Pick(SessionTypeNames.FreeRide),
            Pick(SessionTypeNames.FreeRide),
            Pick(SessionTypeNames.Race)
        };
        var offsets = new[] { 0.0, 0.8, -0.5 };

        var dayOffset = 0;
        foreach (var (email, baseSeconds) in drivers)
        {
            var driver = await userManager.FindByEmailAsync(email);
            if (driver is null)
            {
                return;
            }

            for (var i = 0; i < sessionTypes.Length; i++)
            {
                dayOffset++;
                var start = DateTime.UtcNow.Date.AddDays(-(dayOffset + 2)).AddHours(10);

                var session = new Session
                {
                    TrackId = track.Id,
                    KartId = kart.Id,
                    SessionTypeId = sessionTypes[i].Id,
                    StartTime = start,
                    EndTime = start.AddHours(1),
                    Price = 50m,
                    Status = SessionStatus.Completed
                };

                context.LapResults.Add(new LapResult
                {
                    Session = session,
                    DriverId = driver.Id,
                    LapTime = TimeSpan.FromSeconds(baseSeconds + offsets[i]),
                    Position = 1
                });

                context.Reservations.Add(new Reservation
                {
                    Session = session,
                    DriverId = driver.Id,
                    TotalPrice = session.Price,
                    Status = ReservationStatus.Completed,
                    CreatedAt = start.AddDays(-1)
                });
            }
        }

        await context.SaveChangesAsync();
    }
}