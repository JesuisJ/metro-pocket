// Shared data contract v1 (shared/api-contracts/journey.schema.json). Port of the Kotlin `Models.kt`.
using System;
using System.Collections.Generic;
using System.Linq;

namespace MetroPocket.Core;

/// <summary>Where the data came from. DEMO must always be shown with a DEMO badge (no setting hides it).</summary>
public enum DataSource { Demo, Prim }

/// <summary>Provider-level condition. Anything but Ok → Mochi UNKNOWN, no time asserted.</summary>
public enum DataCondition { Ok, NoData, ApiError, NoRoute, LocationDenied }

public enum PlaceKind { Origin, Stop, Home }

public enum LegMode { Walk, Metro, Rer, Bus, Tram, Train, Transfer }

public static class Enums
{
    public static DataSource Source(string s) => s switch
    {
        "demo" => DataSource.Demo,
        "prim" => DataSource.Prim,
        _ => throw new JsonException($"bad source {s}"),
    };

    public static DataCondition Condition(string s) => s switch
    {
        "ok" => DataCondition.Ok,
        "noData" => DataCondition.NoData,
        "apiError" => DataCondition.ApiError,
        "noRoute" => DataCondition.NoRoute,
        "locationDenied" => DataCondition.LocationDenied,
        _ => throw new JsonException($"bad condition {s}"),
    };

    public static PlaceKind Kind(string s) => s switch
    {
        "origin" => PlaceKind.Origin,
        "stop" => PlaceKind.Stop,
        "home" => PlaceKind.Home,
        _ => throw new JsonException($"bad place kind {s}"),
    };

    public static LegMode Mode(string s) => s switch
    {
        "walk" => LegMode.Walk,
        "metro" => LegMode.Metro,
        "rer" => LegMode.Rer,
        "bus" => LegMode.Bus,
        "tram" => LegMode.Tram,
        "train" => LegMode.Train,
        "transfer" => LegMode.Transfer,
        _ => throw new JsonException($"bad mode {s}"),
    };

    /// <summary>Public-transport legs (the ones you board).</summary>
    public static bool IsTransit(this LegMode m) => m != LegMode.Walk && m != LegMode.Transfer;
}

public sealed record Place(PlaceKind Kind, string? Name = null);

public sealed record Leg(
    LegMode Mode,
    string? Line,
    string? Direction,
    Place From,
    Place To,
    DateTimeOffset Departure,
    DateTimeOffset Arrival,
    int? Stops = null,
    int? DistanceMeters = null,
    int? WalkMinutes = null,
    int? WaitMinutes = null)
{
    /// <summary>Real elapsed minutes (DST-safe).</summary>
    public int DurationMinutes => ServiceTime.WholeMinutes(Departure, Arrival);
}

public sealed record Journey(
    // Route start. The first walk is already included, so the margin is subtracted only once.
    DateTimeOffset Departure,
    DateTimeOffset Arrival,
    // True only when the provider confirmed there is no later route home.
    bool IsLastOfService,
    bool Realtime,
    IReadOnlyList<Leg> Legs)
{
    public int DurationMinutes => ServiceTime.WholeMinutes(Departure, Arrival);
    public IReadOnlyList<Leg> TransitLegs => Legs.Where(l => l.Mode.IsTransit()).ToList();
    /// <summary>Boarding of the first vehicle: "Dernier M6" / "Last M6".</summary>
    public Leg? LastBoarding => TransitLegs.FirstOrDefault();
    public int TransferCount => Math.Max(0, TransitLegs.Count - 1);
    /// <summary>Walk legs plus the walking part of transfers.</summary>
    public int WalkingMinutes => Legs.Sum(l => l.Mode switch
    {
        LegMode.Walk => l.DurationMinutes,
        LegMode.Transfer => l.WalkMinutes ?? 0,
        _ => 0,
    });
}

public sealed record NextDepartures(
    string Line,
    LegMode Mode,
    string Stop,
    string Direction,
    int WalkMinutes,
    // Stops drawn on the simulated track (Mock only).
    IReadOnlyList<string>? Track,
    int? TrackStopIndex,
    IReadOnlyList<DateTimeOffset> Times);

/// <summary>Expected results stored in fixtures (tests only).</summary>
public sealed record Checkpoint(
    string? Label,
    DateTimeOffset? Now,
    // Absent = fresh data (fetchedAt == now).
    DateTimeOffset? FetchedAt,
    MochiState Mochi,
    int? RemainingMinutes,
    string? RecommendedDeparture,
    bool RecommendedNextDay,
    bool? Stale,
    int? NextInMinutes,
    CatchStatus? NextCatch);

/// <summary>One snapshot returned by a <see cref="ITransitDataProvider"/>.</summary>
public sealed record TransitScenario(
    int SchemaVersion,
    string Id,
    string? Description,
    DataSource Source,
    string TimeZone,
    DateTimeOffset? FetchedAt,
    DateTimeOffset? Now,
    DataCondition Condition,
    Place Origin,
    Journey? Journey,
    NextDepartures? NextDepartures,
    IReadOnlyList<Checkpoint> Checkpoints)
{
    public static TransitScenario Decode(string text)
    {
        if (Json.Parse(text) is not Dictionary<string, object> o) throw new JsonException("root is not an object");
        return ScenarioDecoder.Scenario(o);
    }
}

internal static class ScenarioDecoder
{
    private static DateTimeOffset? Date(string? s) =>
        s is null ? null : ServiceTime.ParseIso(s) ?? throw new JsonException($"Invalid ISO 8601 date: {s}");

    private static DateTimeOffset ReqDate(Dictionary<string, object> o, string k) => Date(o.Req(k))!.Value;

    private static Dictionary<string, object> AsObj(object v, string what) =>
        v as Dictionary<string, object> ?? throw new JsonException($"{what} is not an object");

    private static string AsStr(object v, string what) => v as string ?? throw new JsonException($"{what} is not a string");

    public static Place Place(Dictionary<string, object> o) => new(Enums.Kind(o.Req("kind")), o.Str("name"));

    public static Leg Leg(Dictionary<string, object> o) => new(
        Mode: Enums.Mode(o.Req("mode")),
        Line: o.Str("line"),
        Direction: o.Str("direction"),
        From: Place(o.Obj("from") ?? throw new JsonException("leg.from")),
        To: Place(o.Obj("to") ?? throw new JsonException("leg.to")),
        Departure: ReqDate(o, "departure"),
        Arrival: ReqDate(o, "arrival"),
        Stops: o.Int("stops"),
        DistanceMeters: o.Int("distanceMeters"),
        WalkMinutes: o.Int("walkMinutes"),
        WaitMinutes: o.Int("waitMinutes"));

    public static Journey Journey(Dictionary<string, object> o) => new(
        Departure: ReqDate(o, "departure"),
        Arrival: ReqDate(o, "arrival"),
        IsLastOfService: o.Bool("isLastOfService") ?? throw new JsonException("journey.isLastOfService"),
        Realtime: o.Bool("realtime") ?? false,
        Legs: (o.List("legs") ?? throw new JsonException("journey.legs")).Select(l => Leg(AsObj(l, "leg"))).ToList());

    public static NextDepartures Next(Dictionary<string, object> o) => new(
        Line: o.Req("line"),
        Mode: Enums.Mode(o.Req("mode")),
        Stop: o.Req("stop"),
        Direction: o.Req("direction"),
        WalkMinutes: o.Int("walkMinutes") ?? throw new JsonException("walkMinutes"),
        Track: o.List("track")?.Select(t => AsStr(t, "track")).ToList(),
        TrackStopIndex: o.Int("trackStopIndex"),
        Times: (o.List("times") ?? new List<object>()).Select(t => Date(AsStr(t, "time"))!.Value).ToList());

    public static Checkpoint Checkpoint(Dictionary<string, object> o)
    {
        var n = o.Obj("next");
        var c = n?.Str("catch");
        return new Checkpoint(
            Label: o.Str("label"),
            Now: Date(o.Str("now")),
            FetchedAt: Date(o.Str("fetchedAt")),
            Mochi: MochiStates.Of(o.Req("mochi")),
            RemainingMinutes: o.Int("remainingMinutes"),
            RecommendedDeparture: o.Str("recommendedDeparture"),
            RecommendedNextDay: o.Bool("recommendedNextDay") ?? false,
            Stale: o.Bool("stale"),
            NextInMinutes: n?.Int("inMinutes"),
            NextCatch: c is null ? null : CatchStatuses.Of(c));
    }

    public static TransitScenario Scenario(Dictionary<string, object> o) => new(
        SchemaVersion: o.Int("schemaVersion") ?? throw new JsonException("schemaVersion"),
        Id: o.Req("id"),
        Description: o.Str("description"),
        Source: Enums.Source(o.Req("source")),
        TimeZone: o.Req("timeZone"),
        FetchedAt: Date(o.Str("fetchedAt")),
        Now: Date(o.Str("now")),
        Condition: Enums.Condition(o.Req("condition")),
        Origin: o.Obj("origin") is { } og ? Place(og) : new Place(PlaceKind.Origin),
        Journey: o.Obj("journey") is { } j ? Journey(j) : null,
        NextDepartures: o.Obj("nextDepartures") is { } nd ? Next(nd) : null,
        Checkpoints: (o.List("checkpoints") ?? new List<object>()).Select(c => Checkpoint(AsObj(c, "checkpoint"))).ToList());
}
