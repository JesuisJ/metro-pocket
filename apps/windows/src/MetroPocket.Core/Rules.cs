// Departure, Mochi and catch rules. Port of the Kotlin `Rules.kt` (same constants, same boundaries;
// a unit test checks them against shared/design-tokens/tokens.json).
using System;

namespace MetroPocket.Core;

/// <summary>Mochi states (docs/DESIGN.md). Derived from data only, never set by hand.</summary>
public enum MochiState { IDLE, READY, RUN, DEADLINE_PASSED, MISSED, UNKNOWN }

/// <summary>"Can I catch the next train?" badge. Separate from the recommended-departure margin.</summary>
public enum CatchStatus { Catchable, Tight, TooLate }

public static class MochiStates
{
    public static readonly MochiState[] All = (MochiState[])Enum.GetValues(typeof(MochiState));

    public static string Raw(this MochiState s) => s.ToString();

    /// <summary>2-frame animation period in seconds.</summary>
    public static double FramePeriod(this MochiState s) => s switch
    {
        MochiState.IDLE => 1.6,
        MochiState.READY => 0.9,
        MochiState.RUN => 0.36,
        MochiState.DEADLINE_PASSED => 0.8,
        MochiState.MISSED => 1.3,
        _ => 0.9,
    };

    public static MochiState Of(string s)
    {
        foreach (var m in All) if (m.Raw() == s) return m;
        throw new JsonException($"bad mochi {s}");
    }
}

public static class CatchStatuses
{
    public static string Raw(this CatchStatus c) => c switch
    {
        CatchStatus.Catchable => "catchable",
        CatchStatus.Tight => "tight",
        _ => "tooLate",
    };

    public static CatchStatus Of(string s) => s switch
    {
        "catchable" => CatchStatus.Catchable,
        "tight" => CatchStatus.Tight,
        "tooLate" => CatchStatus.TooLate,
        _ => throw new JsonException($"bad catch {s}"),
    };
}

/// <summary>Why a journey cannot be trusted.</summary>
public abstract record JourneyIssue
{
    public sealed record Empty : JourneyIssue;
    public sealed record LegEndsBeforeStart(int Index) : JourneyIssue;
    /// <summary>Next leg leaves before this one arrives (impossible transfer).</summary>
    public sealed record Gap(int AfterLeg) : JourneyIssue;
    /// <summary>journey.departure/arrival differ from first/last leg.</summary>
    public sealed record BoundsMismatch : JourneyIssue;
}

public static class Rules
{
    /// <summary>Safety margin for the recommended departure (home countdown).</summary>
    public const int RecommendedMarginMinutes = 5;
    /// <summary>Separate margin used only for the next-departure badge.</summary>
    public const int CatchMarginMinutes = 2;
    /// <summary>Data older than this is flagged as stale.</summary>
    public const int StaleAfterMinutes = 10;
    public const int IdleAboveMinutes = 30;
    public const int RunBelowMinutes = 10;

    /// <summary>Recommended departure = route start − 5 min. The first walk is already inside the route start.</summary>
    public static DateTimeOffset RecommendedDeparture(Journey j) => j.Departure.AddMinutes(-RecommendedMarginMinutes);

    public static Core.MochiState MochiState(int remainingMinutes, bool routeHasLeft)
    {
        if (routeHasLeft) return Core.MochiState.MISSED;
        if (remainingMinutes < 0) return Core.MochiState.DEADLINE_PASSED;
        if (remainingMinutes < RunBelowMinutes) return Core.MochiState.RUN;
        if (remainingMinutes <= IdleAboveMinutes) return Core.MochiState.READY;
        return Core.MochiState.IDLE;
    }

    /// <summary>spare = minutes until the train − walk. ≥ 2 catchable, 0…1 tight, &lt; 0 too late.</summary>
    public static Core.CatchStatus CatchStatus(int inMinutes, int walkMinutes)
    {
        var spare = inMinutes - walkMinutes;
        if (spare < 0) return Core.CatchStatus.TooLate;
        if (spare < CatchMarginMinutes) return Core.CatchStatus.Tight;
        return Core.CatchStatus.Catchable;
    }

    /// <summary>Checks that every leg and every transfer is actually possible.</summary>
    public static JourneyIssue? Validate(Journey j)
    {
        if (j.Legs.Count == 0) return new JourneyIssue.Empty();
        for (var i = 0; i < j.Legs.Count; i++)
            if (j.Legs[i].Arrival < j.Legs[i].Departure) return new JourneyIssue.LegEndsBeforeStart(i);
        for (var i = 0; i < j.Legs.Count - 1; i++)
            if (j.Legs[i].Arrival > j.Legs[i + 1].Departure) return new JourneyIssue.Gap(i);
        if (j.Legs[0].Departure != j.Departure || j.Legs[j.Legs.Count - 1].Arrival != j.Arrival) return new JourneyIssue.BoundsMismatch();
        return null;
    }
}

/// <summary>
/// Wall-clock animation steps, reduced modulo a period that is a multiple of every cycle we use
/// (2 frames, 24 train steps). Always ≥ 0 (regression of the first Android build: Int overflow).
/// </summary>
public static class AnimationClock
{
    private const long Period = 24L * 1000L;

    public static int Step(long epochMs, long stepMs)
    {
        if (stepMs <= 0) throw new ArgumentOutOfRangeException(nameof(stepMs));
        return (int)ServiceTime.FloorMod(ServiceTime.FloorDiv(epochMs, stepMs), Period);
    }

    /// <summary>Frame (0 or 1) of a 2-frame Mochi animation with the given full period in seconds.</summary>
    public static int MochiFrame(long epochMs, double framePeriodSeconds) => Step(epochMs, (long)(framePeriodSeconds * 500)) % 2;
}
