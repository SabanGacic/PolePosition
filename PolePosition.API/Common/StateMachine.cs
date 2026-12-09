using PolePosition.API.Models;

namespace PolePosition.API.Common;

public sealed class StateMachine<TStatus> where TStatus : struct, Enum
{
    private readonly Dictionary<TStatus, TStatus[]> _transitions;

    public StateMachine(Dictionary<TStatus, TStatus[]> transitions)
    {
        _transitions = transitions;
    }

    public bool CanTransition(TStatus from, TStatus to)
        => _transitions.TryGetValue(from, out var allowed) && allowed.Contains(to);

    public void EnsureTransition(TStatus from, TStatus to, string entityName)
    {
        if (!CanTransition(from, to))
            throw new BusinessException($"{entityName}: prijelaz iz statusa '{from}' u '{to}' nije dozvoljen.");
    }
}

public static class StateMachines
{
    public static readonly StateMachine<SessionStatus> Session = new(new()
    {
        [SessionStatus.Pending] = new[] { SessionStatus.Confirmed, SessionStatus.Cancelled },
        [SessionStatus.Confirmed] = new[] { SessionStatus.Completed, SessionStatus.Cancelled },
        [SessionStatus.Completed] = Array.Empty<SessionStatus>(),
        [SessionStatus.Cancelled] = Array.Empty<SessionStatus>()
    });

    public static readonly StateMachine<ReservationStatus> Reservation = new(new()
    {
        [ReservationStatus.Pending] = new[] { ReservationStatus.Confirmed, ReservationStatus.Cancelled },
        [ReservationStatus.Confirmed] = new[] { ReservationStatus.Completed, ReservationStatus.Cancelled },
        [ReservationStatus.Completed] = Array.Empty<ReservationStatus>(),
        [ReservationStatus.Cancelled] = Array.Empty<ReservationStatus>()
    });
}