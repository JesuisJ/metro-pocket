// Everything the Home / Route screens show, computed from ONE scenario and ONE `now`
// (port of the Kotlin `HomeStatus.kt`, itself a line-for-line port of Swift `HomeStatusEngine`).
using System;
using System.Collections.Generic;
using System.Linq;

namespace MetroPocket.Core;

/// <summary>Why no time can be asserted (Mochi UNKNOWN), or why MISSED could not be confirmed.</summary>
public enum UnknownReason { NoData, ApiError, NoRoute, LocationDenied, TransferInvalid, NotLast }

public static class UnknownReasons
{
    public static readonly UnknownReason[] All = (UnknownReason[])Enum.GetValues(typeof(UnknownReason));

    public static string Raw(this UnknownReason r) => r switch
    {
        UnknownReason.NoData => "noData",
        UnknownReason.ApiError => "apiError",
        UnknownReason.NoRoute => "noRoute",
        UnknownReason.LocationDenied => "locationDenied",
        UnknownReason.TransferInvalid => "transferInvalid",
        _ => "notLast",
    };
}

public sealed record UpcomingDeparture(
    DateTimeOffset Time,
    int InMinutes,
    CatchStatus CatchStatus,
    // This departure is the boarding of the last route home.
    bool IsLastBoarding);

public sealed record HomeStatus(DateTimeOffset? Now, DataSource Source, DateTimeOffset? FetchedAt)
{
    public MochiState Mochi { get; init; } = MochiState.UNKNOWN;
    public UnknownReason? Reason { get; init; }
    /// <summary>null whenever the route cannot be trusted (UNKNOWN): the UI then shows no time at all.</summary>
    public Journey? Journey { get; init; }
    public DateTimeOffset? RecommendedDeparture { get; init; }
    /// <summary>Whole minutes until the recommended departure (negative once passed). null for MISSED / UNKNOWN.</summary>
    public int? RemainingMinutes { get; init; }
    public NextDepartures? NextDepartures { get; init; }
    public IReadOnlyList<UpcomingDeparture> Upcoming { get; init; } = Array.Empty<UpcomingDeparture>();
    public bool IsStale { get; init; }
    public int? DataAgeMinutes { get; init; }

    public bool IsKnown => Mochi != MochiState.UNKNOWN;
    public bool ShowsCountdown => RemainingMinutes != null;
    public DateTimeOffset? RouteStart => Journey?.Departure;
    public DateTimeOffset? LastBoarding => Journey?.LastBoarding?.Departure;
    public DateTimeOffset? Arrival => Journey?.Arrival;

    public bool IsNextDay(DateTimeOffset t) => ServiceTime.IsNextDay(t, Now);

    /// <summary>Show the "+1 = next day" legend only when at least one shown time carries the tag.</summary>
    public bool ShowsPlusOneLegend => Journey is { } j && Now != null && (IsNextDay(j.Departure) || IsNextDay(j.Arrival));
}

public static class HomeStatusEngine
{
    public static HomeStatus Compute(TransitScenario scenario, DateTimeOffset? now, DateTimeOffset? fetchedAt = null)
    {
        var fetched = fetchedAt ?? scenario.FetchedAt;
        var st = new HomeStatus(now, scenario.Source, fetched);
        if (now is not { } n) return st with { Reason = UnknownReason.NoData };
        switch (scenario.Condition)
        {
            case DataCondition.Ok: break;
            case DataCondition.NoData: return st with { Reason = UnknownReason.NoData };
            case DataCondition.ApiError: return st with { Reason = UnknownReason.ApiError };
            case DataCondition.NoRoute: return st with { Reason = UnknownReason.NoRoute };
            case DataCondition.LocationDenied: return st with { Reason = UnknownReason.LocationDenied };
        }
        if (scenario.Journey is not { } journey) return st with { Reason = UnknownReason.NoRoute };
        if (Rules.Validate(journey) != null) return st with { Reason = UnknownReason.TransferInvalid };

        if (fetched is { } f)
        {
            var age = ServiceTime.WholeMinutes(f, n);
            st = st with { DataAgeMinutes = Math.Max(0, age), IsStale = age > Rules.StaleAfterMinutes };
        }

        var routeHasLeft = n > journey.Departure;
        // We cannot claim "last ride missed" without confirmation: unknown, ask for fresh data.
        if (routeHasLeft && !journey.IsLastOfService) return st with { Reason = UnknownReason.NotLast };
        st = st with { Journey = journey, NextDepartures = scenario.NextDepartures };
        if (routeHasLeft) return st with { Mochi = MochiState.MISSED };

        var recommended = Rules.RecommendedDeparture(journey);
        var remaining = ServiceTime.WholeMinutes(n, recommended);
        st = st with
        {
            RecommendedDeparture = recommended,
            RemainingMinutes = remaining,
            Mochi = Rules.MochiState(remaining, routeHasLeft: false),
        };
        if (scenario.NextDepartures is not { } deps) return st;
        var lastBoard = journey.LastBoarding?.Departure;
        var upcoming = deps.Times.Where(t => t > n).OrderBy(t => t).Take(2).Select(t =>
        {
            var inMin = ServiceTime.WholeMinutes(n, t);
            return new UpcomingDeparture(t, inMin, Rules.CatchStatus(inMin, deps.WalkMinutes), IsLastBoarding: t == lastBoard);
        }).ToList();
        return st with { Upcoming = upcoming };
    }
}

/// <summary>
/// DEMO clock: starts at the scenario's own "now" and runs in real time (or stays paused).
/// Countdown, Mochi and badges are all computed from this single clock.
/// </summary>
public sealed record DemoClock(DateTimeOffset? Base, DateTimeOffset StartedAt, long? PausedElapsedMs = null)
{
    public bool IsPaused => PausedElapsedMs != null;

    public long ElapsedMs(DateTimeOffset real) =>
        PausedElapsedMs ?? Math.Max(0L, real.ToUnixTimeMilliseconds() - StartedAt.ToUnixTimeMilliseconds());

    public DateTimeOffset? Now(DateTimeOffset real) => Base?.AddMilliseconds(ElapsedMs(real));

    public DemoClock Paused(DateTimeOffset real) => IsPaused ? this : this with { PausedElapsedMs = ElapsedMs(real) };

    public DemoClock Resumed(DateTimeOffset real) =>
        PausedElapsedMs is { } p ? this with { StartedAt = real.AddMilliseconds(-p), PausedElapsedMs = null } : this;

    public static DemoClock Start(DateTimeOffset? @base, DateTimeOffset real, bool paused) => new(@base, real, paused ? 0L : null);
}
