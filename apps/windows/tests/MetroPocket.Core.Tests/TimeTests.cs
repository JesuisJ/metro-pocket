// Europe/Paris time, midnight and DST (same cases as the Swift / Kotlin / C time tests), plus Windows-specific checks:
// the IANA id and the Windows registry zone must give the same offsets, and a dense sweep of every fixture must give
// the same results on Windows, Ubuntu and macOS (digest committed in expected-sweep.sha256).
using System;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using MetroPocket.Core;

namespace MetroPocket.Core.Tests;

public static class TimeTests
{
    private static DateTimeOffset P(string iso) => Repo.Paris(iso);

    [Test]
    public static void MidnightCrossingCountdown() =>
        A.Eq(18, ServiceTime.WholeMinutes(P("2026-11-27T23:49:00+01:00"), P("2026-11-28T00:07:00+01:00")));

    [Test]
    public static void WholeMinutesRoundsTowardMinusInfinity()
    {
        var t = P("2026-11-28T00:07:00+01:00");
        A.Eq(0, ServiceTime.WholeMinutes(t, t.AddSeconds(59)));
        A.Eq(-1, ServiceTime.WholeMinutes(t, t.AddSeconds(-1)));
        A.Eq(-2, ServiceTime.WholeMinutes(t, t.AddSeconds(-61)));
    }

    [Test]
    public static void DisplayIsParisTimeWhateverThePcZone()
    {
        // The suite runs under several PC time zones in CI (UTC, Korea, US Eastern); the result never changes.
        A.Eq("23:49", ServiceTime.Hm(P("2026-11-27T22:49:00Z")));
        A.Eq("23:30", ServiceTime.Hm(P("2026-07-01T21:30:00Z"))); // summer, +02:00
        A.Eq("23:49", ServiceTime.Hm(P("2026-11-28T07:49:00+09:00")));
    }

    [Test]
    public static void PlusOneRule()
    {
        var before = P("2026-11-27T23:49:00+01:00");
        var after = P("2026-11-28T00:01:00+01:00");
        var t = P("2026-11-28T00:07:00+01:00");
        A.True(ServiceTime.IsNextDay(t, before));
        A.False(ServiceTime.IsNextDay(t, after));
        A.False(ServiceTime.IsNextDay(P("2026-11-27T23:55:00+01:00"), before));
        A.False(ServiceTime.IsNextDay(t, null));
    }

    [Test]
    public static void ServiceDayRunsUntilFourAM()
    {
        A.Eq(new DateOnly(2026, 11, 27), ServiceTime.ServiceDay(P("2026-11-28T00:46:00+01:00")));
        A.Eq(new DateOnly(2026, 11, 28), ServiceTime.ServiceDay(P("2026-11-28T04:00:00+01:00")));
    }

    [Test]
    public static void DstSpringJourneyLastsRealMinutes()
    {
        var j = Repo.Fixture("dst-spring").Journey!;
        A.Eq("01:50", ServiceTime.Hm(j.Departure));
        A.Eq("03:16", ServiceTime.Hm(j.Arrival));
        A.Eq(26, j.DurationMinutes); // not 86: the clock jumped from 02:00 to 03:00
        A.Eq(15, j.Legs[1].DurationMinutes);
        A.Eq(1, ServiceTime.UtcOffsetHours(j.Departure));
        A.Eq(2, ServiceTime.UtcOffsetHours(j.Arrival));
    }

    [Test]
    public static void DstAutumnJourneyArrivesBeforeItLeavesOnTheWallClock()
    {
        var s = Repo.Fixture("dst-autumn");
        var j = s.Journey!;
        A.Eq("02:50", ServiceTime.Hm(j.Departure));
        A.Eq("02:15", ServiceTime.Hm(j.Arrival));
        A.Eq(25, j.DurationMinutes); // not −35 and not 85
        A.Null(Rules.Validate(j));
        A.False(ServiceTime.IsNextDay(j.Arrival, s.Now));
        // 02:05 CET is after 02:50 CEST: the route has left although 02:05 < 02:50 on the wall clock.
        A.Eq(MochiState.MISSED, HomeStatusEngine.Compute(s, P("2026-10-25T02:05:00+01:00")).Mochi);
    }

    [Test]
    public static void DstAutumnRepeatedWallTimesAreDistinctDepartures()
    {
        var times = Repo.Fixture("dst-autumn").NextDepartures!.Times;
        A.Eq("02:25", ServiceTime.Hm(times[0]));
        A.Eq("02:25", ServiceTime.Hm(times[2]));
        A.Eq(3600L, times[2].ToUnixTimeSeconds() - times[0].ToUnixTimeSeconds());
    }

    [Test]
    public static void ParserAcceptsFractionalSecondsAndRejectsGarbage()
    {
        A.True(ServiceTime.ParseIso("2026-11-27T23:49:00.000+01:00") != null);
        A.True(ServiceTime.ParseIso("2026-11-27T22:49:00Z") != null);
        A.Eq(P("2026-11-27T22:49:00Z"), P("2026-11-27T23:49:00+01:00"), "same instant");
        A.Null(ServiceTime.ParseIso("23:49"));
        A.Null(ServiceTime.ParseIso("2026-11-27T23:49:00")); // no offset: ambiguous, rejected
        A.Null(ServiceTime.ParseIso("2026-13-27T23:49:00+01:00"));
        A.Null(ServiceTime.ParseIso("2026-02-30T23:49:00+01:00"));
        A.Null(ServiceTime.ParseIso("2026-11-27 23:49:00+01:00"));
    }

    /// <summary>2026 European transitions: last Sunday of March / October at 01:00 UTC.</summary>
    [Test]
    public static void TransitionsOf2026AreAtOneAmUtc()
    {
        A.Eq(1, ServiceTime.UtcOffsetHours(P("2026-03-29T00:59:59Z")));
        A.Eq(2, ServiceTime.UtcOffsetHours(P("2026-03-29T01:00:00Z")));
        A.Eq(2, ServiceTime.UtcOffsetHours(P("2026-10-25T00:59:59Z")));
        A.Eq(1, ServiceTime.UtcOffsetHours(P("2026-10-25T01:00:00Z")));
        A.Eq("01:59", ServiceTime.Hm(P("2026-03-29T00:59:00Z")));
        A.Eq("03:00", ServiceTime.Hm(P("2026-03-29T01:00:00Z")));
        A.Eq("02:59", ServiceTime.Hm(P("2026-10-25T00:59:00Z")));
        A.Eq("02:00", ServiceTime.Hm(P("2026-10-25T01:00:00Z")));
    }

    /// <summary>
    /// On Windows the IANA id is mapped to the registry zone "Romance Standard Time". Both ids must give the same
    /// offset at every hour from 2020 to 2030 (on Linux / macOS the Windows id is mapped the other way through ICU).
    /// </summary>
    [Test]
    public static void IanaAndWindowsZoneIdsAgree()
    {
        TimeZoneInfo win;
        try
        {
            win = TimeZoneInfo.FindSystemTimeZoneById(ServiceTime.WindowsZoneId);
        }
        catch (TimeZoneNotFoundException)
        {
            throw new SkipException($"{ServiceTime.WindowsZoneId} not resolvable on this OS");
        }
        var t = new DateTimeOffset(2020, 1, 1, 0, 0, 0, TimeSpan.Zero);
        var end = new DateTimeOffset(2031, 1, 1, 0, 0, 0, TimeSpan.Zero);
        var n = 0;
        for (; t < end; t = t.AddHours(1), n++)
            A.Eq(ServiceTime.Zone.GetUtcOffset(t), win.GetUtcOffset(t), t.ToString("O"));
        A.True(n > 90_000, $"hours checked: {n}");
    }

    /// <summary>
    /// Dense sweep: every fixture, every minute from 60 min before to 90 min after its "now".
    /// The digest must be identical on every OS and every PC time zone (Windows registry rules vs tzdata vs macOS).
    /// </summary>
    [Test]
    public static void SweepDigestIsTheSameOnEveryOs()
    {
        var text = Sweep.Text();
        var digest = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(text))).ToLowerInvariant();
        var outPath = Environment.GetEnvironmentVariable("MP_SWEEP_OUT");
        if (!string.IsNullOrEmpty(outPath)) File.WriteAllText(outPath, text, new UTF8Encoding(false));
        Console.WriteLine($"  sweep: {text.Count(c => c == '\n')} lines, sha256 {digest}");
        var expectedFile = Path.Combine(Repo.Root, "apps", "windows", "tests", "MetroPocket.Core.Tests", "expected-sweep.sha256");
        var expected = File.ReadAllText(expectedFile).Trim();
        A.Eq(expected, digest, "sweep digest (see MP_SWEEP_OUT for the full text)");
    }

    /// <summary>
    /// TASK 011-B: the same sweep compared line by line with shared/expected/sweep.txt, produced by the independent
    /// Python reference (scripts/reference-sweep.py). The Swift, Kotlin and C cores check the same file.
    /// </summary>
    [Test]
    public static void SweepMatchesIndependentReference()
    {
        var mine = Sweep.Text().Split('\n');
        var expected = File.ReadAllText(Path.Combine(Repo.Root, "shared", "expected", "sweep.txt"), Encoding.UTF8).Split('\n');
        var diffs = mine.Zip(expected).Select((p, i) => (p, i)).Where(x => x.p.First != x.p.Second).ToList();
        foreach (var (p, i) in diffs.Take(10)) Console.WriteLine($"  line {i + 1}\n    c#:        {p.First}\n    reference: {p.Second}");
        A.Eq(0, diffs.Count, "lines differing from shared/expected/sweep.txt");
        A.Eq(expected.Length, mine.Length, "sweep line count");
        A.True(mine.Length > 1300, "sweep length");
    }
}

public static class Sweep
{
    public static string Text()
    {
        var b = new StringBuilder();
        foreach (var name in MockTransitDataProvider.FixtureNames)
        {
            var s = Repo.Fixture(name);
            if (s.Now is not { } now) continue;
            for (var m = -60; m <= 90; m++)
            {
                var t = now.AddMinutes(m);
                var st = HomeStatusEngine.Compute(s, t, t);
                var up = st.Upcoming.FirstOrDefault();
                b.Append(name).Append('|').Append(t.UtcDateTime.ToString("yyyy-MM-ddTHH:mmZ", System.Globalization.CultureInfo.InvariantCulture))
                    .Append('|').Append(ServiceTime.Hm(t))
                    .Append('|').Append(st.Mochi.Raw())
                    .Append('|').Append(st.Reason?.Raw() ?? "-")
                    .Append('|').Append(st.RemainingMinutes?.ToString(System.Globalization.CultureInfo.InvariantCulture) ?? "-")
                    .Append('|').Append(st.RecommendedDeparture is { } r ? ServiceTime.Hm(r) + (st.IsNextDay(r) ? "+1" : "") : "-")
                    .Append('|').Append(st.RouteStart is { } rs ? ServiceTime.Hm(rs) : "-")
                    .Append('|').Append(st.Arrival is { } ar ? ServiceTime.Hm(ar) + (st.IsNextDay(ar) ? "+1" : "") : "-")
                    .Append('|').Append(up is null ? "-" : $"{ServiceTime.Hm(up.Time)}/{up.InMinutes}/{up.CatchStatus.Raw()}/{(up.IsLastBoarding ? "last" : "")}")
                    .Append('|').Append(st.ShowsPlusOneLegend ? "legend" : "")
                    .Append('|').Append(ServiceTime.ServiceDay(t).ToString("yyyy-MM-dd", System.Globalization.CultureInfo.InvariantCulture))
                    .Append('\n');
            }
        }
        return b.ToString();
    }
}
