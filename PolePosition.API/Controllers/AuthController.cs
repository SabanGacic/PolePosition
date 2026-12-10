using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using PolePosition.API.DTOs;
using PolePosition.API.Services;


namespace PolePosition.API.Controllers;


[ApiController]
[Route("api/[controller]")]
[Authorize]
public class AuthController : ControllerBase
{
    private readonly IAuthService _authService;
    private readonly ICurrentUserService _currentUser;


    public AuthController(IAuthService authService, ICurrentUserService currentUser)
    {
        _authService = authService;
        _currentUser = currentUser;
    }


    [AllowAnonymous]
    [HttpPost("register")]
    public async Task<ActionResult<AuthResponseDto>> Register(RegisterDto dto)
        => Ok(await _authService.RegisterAsync(dto));


    [AllowAnonymous]
    [HttpPost("login")]
    public async Task<ActionResult<AuthResponseDto>> Login(LoginDto dto)
        => Ok(await _authService.LoginAsync(dto));


    [AllowAnonymous]
    [HttpPost("forgot-password")]
    public async Task<ActionResult<MessageDto>> ForgotPassword(ForgotPasswordDto dto)
    {
        await _authService.ForgotPasswordAsync(dto);
        return Ok(new MessageDto
        {
            Message = "Ako račun s tom e-mail adresom postoji, poslali smo kod za resetovanje lozinke."
        });
    }


    [AllowAnonymous]
    [HttpPost("reset-password")]
    public async Task<ActionResult<MessageDto>> ResetPassword(ResetPasswordDto dto)
    {
        await _authService.ResetPasswordAsync(dto);
        return Ok(new MessageDto { Message = "Lozinka je uspješno promijenjena. Sada se možete prijaviti." });
    }


    [HttpPost("logout")]
    public async Task<IActionResult> Logout()
    {
        await _authService.LogoutAsync();
        return NoContent();
    }


    [HttpGet("profile")]
    public async Task<ActionResult<ProfileDto>> GetProfile()
        => Ok(await _authService.GetProfileAsync(_currentUser.UserId));


    [HttpPut("profile")]
    public async Task<ActionResult<ProfileDto>> UpdateProfile(ProfileUpdateDto dto)
        => Ok(await _authService.UpdateProfileAsync(_currentUser.UserId, dto));


    [HttpPost("change-password")]
    public async Task<IActionResult> ChangePassword(ChangePasswordDto dto)
    {
        await _authService.ChangePasswordAsync(_currentUser.UserId, dto);
        return NoContent();
    }
}