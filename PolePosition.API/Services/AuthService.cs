using System.Security.Cryptography;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using PolePosition.API.Common;
using PolePosition.API.Data;
using PolePosition.API.DTOs;
using PolePosition.API.Messaging;
using PolePosition.API.Models;
using PolePosition.Contracts;


namespace PolePosition.API.Services;


public interface IAuthService
{
    Task<AuthResponseDto> RegisterAsync(RegisterDto dto);
    Task<AuthResponseDto> LoginAsync(LoginDto dto);
    Task LogoutAsync();
    Task<ProfileDto> GetProfileAsync(string userId);
    Task<ProfileDto> UpdateProfileAsync(string userId, ProfileUpdateDto dto);
    Task ChangePasswordAsync(string userId, ChangePasswordDto dto);
    Task ForgotPasswordAsync(ForgotPasswordDto dto);
    Task ResetPasswordAsync(ResetPasswordDto dto);
}


public class AuthService : IAuthService
{
    private const int ResetCodeValidityMinutes = 15;
    private const int ResetCodeMaxAttempts = 5;
    private const string InvalidResetCodeMessage = "Kod nije ispravan ili je istekao.";

    private readonly UserManager<ApplicationUser> _userManager;
    private readonly IJwtTokenService _jwtTokenService;
    private readonly ICurrentUserService _currentUser;
    private readonly ApplicationDbContext _context;
    private readonly IMessagePublisher _publisher;


    public AuthService(
        UserManager<ApplicationUser> userManager,
        IJwtTokenService jwtTokenService,
        ICurrentUserService currentUser,
        ApplicationDbContext context,
        IMessagePublisher publisher)
    {
        _userManager = userManager;
        _jwtTokenService = jwtTokenService;
        _currentUser = currentUser;
        _context = context;
        _publisher = publisher;
    }


    public async Task<AuthResponseDto> RegisterAsync(RegisterDto dto)
    {
        var email = dto.Email.Trim();


        var user = new ApplicationUser
        {
            UserName = email,
            Email = email,
            FirstName = dto.FirstName.Trim(),
            LastName = dto.LastName.Trim()
        };


        // Several SaveChanges calls happen inside UserManager, so we wrap them in one transaction
        await using var transaction = await _context.Database.BeginTransactionAsync();


        var createResult = await _userManager.CreateAsync(user, dto.Password);
        if (!createResult.Succeeded)
        {
            throw new BusinessException(MapIdentityErrors(createResult));
        }


        // Role is never taken from the client: every new user is a Driver
        var roleResult = await _userManager.AddToRoleAsync(user, Roles.Driver);
        if (!roleResult.Succeeded)
        {
            throw new BusinessException(MapIdentityErrors(roleResult));
        }


        await transaction.CommitAsync();


        return await BuildResponseAsync(user);
    }


    public async Task<AuthResponseDto> LoginAsync(LoginDto dto)
    {
        var user = await _userManager.FindByEmailAsync(dto.Email.Trim());


        if (user is null || !await _userManager.CheckPasswordAsync(user, dto.Password))
        {
            throw new UnauthorizedException("Neispravan e-mail ili lozinka.");
        }


        return await BuildResponseAsync(user);
    }


    public async Task LogoutAsync()
    {
        var now = DateTime.UtcNow;


        _context.RevokedTokens.Add(new RevokedToken
        {
            Jti = _currentUser.Jti,
            ExpiresAt = _currentUser.TokenExpiresAt,
            RevokedAt = now
        });
        await _context.SaveChangesAsync();


        // Expired tokens are invalid anyway, so their revocation records can be removed
        await _context.RevokedTokens.Where(t => t.ExpiresAt < now).ExecuteDeleteAsync();
    }


    public async Task<ProfileDto> GetProfileAsync(string userId)
        => ToProfile(await FindUserAsync(userId));


    public async Task<ProfileDto> UpdateProfileAsync(string userId, ProfileUpdateDto dto)
    {
        var user = await FindUserAsync(userId);
        user.FirstName = dto.FirstName.Trim();
        user.LastName = dto.LastName.Trim();


        var result = await _userManager.UpdateAsync(user);
        if (!result.Succeeded)
        {
            throw new BusinessException(MapIdentityErrors(result));
        }


        return ToProfile(user);
    }


    public async Task ChangePasswordAsync(string userId, ChangePasswordDto dto)
    {
        var user = await FindUserAsync(userId);
        var result = await _userManager.ChangePasswordAsync(user, dto.CurrentPassword, dto.NewPassword);


        if (!result.Succeeded)
        {
            if (result.Errors.Any(e => e.Code == "PasswordMismatch"))
            {
                throw new BusinessException("Trenutna lozinka nije ispravna.");
            }


            throw new BusinessException(MapIdentityErrors(result));
        }
    }


    public async Task ForgotPasswordAsync(ForgotPasswordDto dto)
    {
        // The response is identical whether or not the account exists, so e-mails cannot be enumerated
        var user = await _userManager.FindByEmailAsync(dto.Email.Trim());
        if (user?.Email is null)
        {
            return;
        }


        var now = DateTime.UtcNow;
        var code = RandomNumberGenerator.GetInt32(0, 1_000_000).ToString("D6");


        await _context.PasswordResetCodes
            .Where(c => c.UserId == user.Id && c.UsedAt == null)
            .ExecuteUpdateAsync(s => s.SetProperty(c => c.UsedAt, now));


        _context.PasswordResetCodes.Add(new PasswordResetCode
        {
            UserId = user.Id,
            CodeHash = _userManager.PasswordHasher.HashPassword(user, code),
            CreatedAt = now,
            ExpiresAt = now.AddMinutes(ResetCodeValidityMinutes)
        });
        await _context.SaveChangesAsync();


        await _publisher.PublishEmailAsync(new EmailNotificationMessage(
            0,
            user.Email,
            user.FirstName,
            "Resetovanje lozinke",
            $"Vaš kod za resetovanje lozinke je {code}. Kod vrijedi {ResetCodeValidityMinutes} minuta. " +
            "Ako niste tražili resetovanje lozinke, zanemarite ovu poruku.",
            now));
    }


    public async Task ResetPasswordAsync(ResetPasswordDto dto)
    {
        var user = await _userManager.FindByEmailAsync(dto.Email.Trim())
                   ?? throw new BusinessException(InvalidResetCodeMessage);


        var now = DateTime.UtcNow;


        var entry = await _context.PasswordResetCodes
            .Where(c => c.UserId == user.Id && c.UsedAt == null && c.ExpiresAt > now)
            .OrderByDescending(c => c.CreatedAt)
            .FirstOrDefaultAsync();


        if (entry is null || entry.Attempts >= ResetCodeMaxAttempts)
        {
            throw new BusinessException(InvalidResetCodeMessage);
        }


        var verification = _userManager.PasswordHasher.VerifyHashedPassword(user, entry.CodeHash, dto.Code);
        if (verification == PasswordVerificationResult.Failed)
        {
            entry.Attempts++;
            await _context.SaveChangesAsync();
            throw new BusinessException(InvalidResetCodeMessage);
        }


        await using var transaction = await _context.Database.BeginTransactionAsync();


        var token = await _userManager.GeneratePasswordResetTokenAsync(user);
        var result = await _userManager.ResetPasswordAsync(user, token, dto.NewPassword);
        if (!result.Succeeded)
        {
            throw new BusinessException(MapIdentityErrors(result));
        }


        entry.UsedAt = now;
        await _context.SaveChangesAsync();
        await transaction.CommitAsync();
    }


    private async Task<ApplicationUser> FindUserAsync(string userId)
        => await _userManager.FindByIdAsync(userId)
           ?? throw new NotFoundException("Korisnik nije pronađen.");


    private static ProfileDto ToProfile(ApplicationUser user) => new()
    {
        FirstName = user.FirstName,
        LastName = user.LastName,
        Email = user.Email ?? string.Empty
    };


    private async Task<AuthResponseDto> BuildResponseAsync(ApplicationUser user)
    {
        var roles = await _userManager.GetRolesAsync(user);
        var (token, expiresAt) = _jwtTokenService.CreateToken(user, roles);


        return new AuthResponseDto
        {
            Token = token,
            ExpiresAt = expiresAt,
            Email = user.Email ?? string.Empty,
            FirstName = user.FirstName,
            LastName = user.LastName,
            Roles = roles.ToList()
        };
    }


    private static string MapIdentityErrors(IdentityResult result)
    {
        var codes = result.Errors.Select(e => e.Code).ToList();


        if (codes.Contains("DuplicateUserName") || codes.Contains("DuplicateEmail"))
        {
            return "Korisnik s ovom e-mail adresom već postoji.";
        }


        if (codes.Any(c => c.StartsWith("Password")))
        {
            return "Lozinka mora imati najmanje 8 znakova, uključujući veliko slovo, malo slovo i broj.";
        }


        return string.Join(" ", result.Errors.Select(e => e.Description));
    }
}