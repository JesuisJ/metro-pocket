// One row of the route timeline: a node (place + time) or a leg (walk / ride / transfer). Port of Kotlin `Timeline.kt`.
using System;
using System.Collections.Generic;
using System.Linq;

namespace MetroPocket.Core;

public enum TimelineKind { Node, Walk, Ride, Transfer, End }

public sealed record TimelineRow(
    TimelineKind Kind,
    DateTimeOffset? Time,
    string Icon,
    string Title,
    string? Subtitle = null,
    // Chip shown before the title (ride) or after the subtitle (boarding node).
    string? Line = null,
    bool ChipInSubtitle = false)
{
    public bool IsLeg => Kind == TimelineKind.Walk || Kind == TimelineKind.Ride || Kind == TimelineKind.Transfer;

    /// <summary>origin → walk → station (board) → ride → station (get off) → … → home.</summary>
    public static IReadOnlyList<TimelineRow> Build(Journey j, L10n l, string origin)
    {
        var rows = new List<TimelineRow>();
        var first = j.Legs[0];
        rows.Add(new TimelineRow(TimelineKind.Node, first.Departure, "pin", origin));
        string Minutes(int n) => $"{n} {l.T("min")}";
        foreach (var leg in j.Legs)
        {
            switch (leg.Mode)
            {
                case LegMode.Walk:
                    rows.Add(new TimelineRow(TimelineKind.Walk, null, "walk", $"{l.T("walk")} · {Minutes(leg.DurationMinutes)}",
                        leg.DistanceMeters is { } d ? $"{d} m" : null));
                    break;
                case LegMode.Transfer:
                    rows.Add(new TimelineRow(TimelineKind.Transfer, null, "transfer", $"{l.T("transfer")} · {Minutes(leg.DurationMinutes)}",
                        $"{l.T("walk")} {Minutes(leg.WalkMinutes ?? 0)} + {l.T("wait")} {Minutes(leg.WaitMinutes ?? 0)}"));
                    break;
                default:
                    var stops = leg.Stops is { } n ? $"{n} {(n == 1 ? l.T("stop1") : l.T("stops"))} · " : "";
                    rows.Add(new TimelineRow(TimelineKind.Node, leg.Departure, "station", leg.From.Name ?? "", l.T("board"), leg.Line, true));
                    rows.Add(new TimelineRow(TimelineKind.Ride, null, leg.Mode == LegMode.Rer ? "rer" : "metro",
                        $"{l.T("dir")} {leg.Direction ?? ""}", stops + Minutes(leg.DurationMinutes), leg.Line));
                    rows.Add(new TimelineRow(TimelineKind.Node, leg.Arrival, "station", leg.To.Name ?? "", l.T("alight")));
                    break;
            }
        }
        var homeTown = j.Legs.LastOrDefault()?.To.Name is { } town ? $" · {town}" : "";
        rows.Add(new TimelineRow(TimelineKind.End, j.Arrival, "home", l.T("arrivalHome"), l.T("home") + homeTown));
        return rows;
    }
}
