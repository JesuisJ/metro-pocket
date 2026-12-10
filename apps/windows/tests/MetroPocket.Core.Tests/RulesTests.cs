// Departure, Mochi and catch rules, Home status, DEMO clock and animation steps. Same cases as the Kotlin RulesTest.
using System;
using System.Collections.Generic;
using System.Linq;
using MetroPocket.Core;

namespace MetroPocket.Core.Tests;

public static class RulesTests
{
    private static DateTimeOffset P(string iso) => Repo.Paris(iso);

    [Test]
    public static void MochiBoundaries()
    {
        var cases = new (int, MochiState)[]
        {
            (31, MochiState.IDLE), (30, MochiState.READY), (10, MochiState.READY), (9, MochiState.RUN),
            (0, MochiState.RUN), (-1, MochiState.DEADLINE_PASSED), (-30, MochiState.DEADLINE_PASSED),
        };
        foreach (var (r, e) in cases) A.Eq(e, Rules.MochiState(r, routeHasLeft: false), r.ToString());
    }

    [Test]
    public static void RouteLeftIsMissedWhateverTheCountdown()
    {
        A.Eq(MochiState.MISSED, Rules.MochiState(50, routeHasLeft: true));
        A.Eq(MochiState.MISSED, Rules.MochiState(-6, routeHasLeft: true));
    }

    [Test]
    public static void CatchBoundaries()
    {
        var cases = new (int, int, CatchStatus)[]
        {
            (5, 3, CatchStatus.Catchable), (4, 3, CatchStatus.Tight), (3, 3, CatchStatus.Tight),
            (2, 3, CatchStatus.TooLate), (0, 0, CatchStatus.Tight), (12, 3, CatchStatus.Catchable),
        };
        foreach (var (inMin, walk, e) in cases) A.Eq(e, Rules.CatchStatus(inMin, walk), $"{inMin}/{walk}");
    }

    [Test]
    public static void MarginsAreSeparate()
    {
        A.Eq(5, Rules.RecommendedMarginMinutes);
        A.Eq(2, Rules.CatchMarginMinutes);
    }

    [Test]
    public static void RecommendedIsRouteStartMinusFiveWithoutDoubleCountingWalk()
    {
        var j = Repo.Fixture("normal").Journey!;
        var rec = Rules.RecommendedDeparture(j);
        A.Eq("00:07", ServiceTime.Hm(rec));
        A.Eq(5, ServiceTime.WholeMinutes(rec, j.Departure));
        A.Eq("00:12", ServiceTime.Hm(j.Departure));
        A.Eq("00:15", ServiceTime.Hm(j.LastBoarding!.Departure));
        A.True(ServiceTime.Hm(rec) != "00:04", "walk not subtracted twice");
    }

    [Test]
    public static void RecommendedAndLastBoardingAreDifferentTimes()
    {
        var st = HomeStatusEngine.Compute(Repo.Fixture("normal"), P("2026-11-27T23:49:00+01:00"));
        var rec = st.RecommendedDeparture!.Value;
        var start = st.RouteStart!.Value;
        var board = st.LastBoarding!.Value;
        A.True(rec < start && start < board);
        A.SetEq(new[] { "00:07", "00:12", "00:15" }, new[] { rec, start, board }.Select(ServiceTime.Hm));
    }

    [Test]
    public static void JourneyTotals()
    {
        var j = Repo.Fixture("normal").Journey!;
        A.Eq(34, j.DurationMinutes);
        A.Eq(1, j.TransferCount);
        A.Eq(13, j.WalkingMinutes); // 3 + 4 (transfer walk) + 6
        A.Eq("M6", j.LastBoarding?.Line);
    }

    [Test]
    public static void ImpossibleTransferIsDetected() =>
        A.Eq<JourneyIssue?>(new JourneyIssue.Gap(2), Rules.Validate(Repo.Fixture("transfer-fail").Journey!));

    [Test]
    public static void EmptyAndReversedLegsAreDetected()
    {
        var j = Repo.Fixture("normal").Journey!;
        A.Eq<JourneyIssue?>(new JourneyIssue.Empty(), Rules.Validate(j with { Legs = new List<Leg>() }));
        var legs = j.Legs.ToList();
        legs[1] = legs[1] with { Arrival = legs[1].Departure.AddSeconds(-60) };
        A.Eq<JourneyIssue?>(new JourneyIssue.LegEndsBeforeStart(1), Rules.Validate(j with { Legs = legs }));
        A.Eq<JourneyIssue?>(new JourneyIssue.BoundsMismatch(), Rules.Validate(j with { Departure = j.Departure.AddSeconds(-60) }));
    }
}

public static class HomeStatusTests
{
    private static DateTimeOffset P(string iso) => Repo.Paris(iso);

    /// <summary>Every checkpoint of every fixture: Mochi, countdown, recommended time, +1, stale, next badge.</summary>
    [Test]
    public static void AllFixtureCheckpoints()
    {
        var checkedCount = 0;
        foreach (var name in MockTransitDataProvider.FixtureNames)
        {
            var s = Repo.Fixture(name);
            foreach (var cp in s.Checkpoints)
            {
                var st = HomeStatusEngine.Compute(s, cp.Now, cp.FetchedAt ?? cp.Now);
                var at = $"{name} @{(cp.Now is { } n ? ServiceTime.Hm(n) : "-")}";
                A.Eq(cp.Mochi, st.Mochi, at);
                A.Eq(cp.RemainingMinutes, st.RemainingMinutes, at);
                A.Eq(cp.RecommendedDeparture, st.RecommendedDeparture is { } r ? ServiceTime.Hm(r) : null, at);
                A.Eq(cp.RecommendedNextDay, st.RecommendedDeparture is { } r2 && st.IsNextDay(r2), at);
                A.Eq(cp.Stale ?? false, st.IsStale, at);
                A.Eq(cp.NextInMinutes, st.Upcoming.FirstOrDefault()?.InMinutes, at);
                A.Eq(cp.NextCatch, st.Upcoming.FirstOrDefault()?.CatchStatus, at);
                checkedCount++;
            }
        }
        Console.WriteLine($"  checkpoints checked: {checkedCount}");
        A.True(checkedCount >= 20, $"checkpoints checked: {checkedCount}");
    }

    [Test]
    public static void AllSixMochiStatesAreReachableFromDemoScenarios()
    {
        var seen = new HashSet<MochiState>();
        foreach (var sc in DemoScenario.MochiStatesList)
        {
            var snap = new MockTransitDataProvider(Repo.Reader, sc).LoadSnapshot();
            var st = HomeStatusEngine.Compute(snap, snap.Now);
            A.Eq(sc.Id, st.Mochi.Raw());
            seen.Add(st.Mochi);
        }
        A.SetEq(MochiStates.All, seen);
    }

    [Test]
    public static void UnknownNeverExposesATime()
    {
        foreach (var name in new[] { "unknown", "no-route", "permission-denied", "api-error", "transfer-fail" })
        {
            var s = Repo.Fixture(name);
            var st = HomeStatusEngine.Compute(s, s.Now);
            A.Eq(MochiState.UNKNOWN, st.Mochi, name);
            A.True(st.Reason != null, name);
            A.True(st.Journey == null && st.RecommendedDeparture == null && st.RemainingMinutes == null, name);
            A.True(st.RouteStart == null && st.LastBoarding == null && st.Arrival == null, name);
            A.True(st.Upcoming.Count == 0 && !st.ShowsCountdown && !st.ShowsPlusOneLegend, name);
        }
    }

    [Test]
    public static void ReasonsAreDistinct()
    {
        var expected = new Dictionary<string, UnknownReason>
        {
            ["unknown"] = UnknownReason.NoData, ["no-route"] = UnknownReason.NoRoute,
            ["permission-denied"] = UnknownReason.LocationDenied, ["api-error"] = UnknownReason.ApiError,
            ["transfer-fail"] = UnknownReason.TransferInvalid,
        };
        foreach (var kv in expected)
        {
            var s = Repo.Fixture(kv.Key);
            A.Eq<UnknownReason?>(kv.Value, HomeStatusEngine.Compute(s, s.Now).Reason, kv.Key);
        }
    }

    [Test]
    public static void MissedOnlyWhenLastRideIsConfirmed()
    {
        var s = Repo.Fixture("normal");
        var after = P("2026-11-28T00:13:00+01:00");
        A.Eq(MochiState.MISSED, HomeStatusEngine.Compute(s, after).Mochi);
        var notLast = s with { Journey = s.Journey! with { IsLastOfService = false } };
        var st = HomeStatusEngine.Compute(notLast, after);
        A.Eq(MochiState.UNKNOWN, st.Mochi);
        A.Eq<UnknownReason?>(UnknownReason.NotLast, st.Reason);
    }

    [Test]
    public static void MissedKeepsTheRouteButNoCountdownOrNextTrain()
    {
        var st = HomeStatusEngine.Compute(Repo.Fixture("normal"), P("2026-11-28T00:17:00+01:00"));
        A.Eq(MochiState.MISSED, st.Mochi);
        A.True(st.Journey != null);
        A.True(st.RemainingMinutes == null && st.RecommendedDeparture == null && st.Upcoming.Count == 0);
    }

    [Test]
    public static void LastBoardingIsFlaggedInUpcoming()
    {
        var st = HomeStatusEngine.Compute(Repo.Fixture("normal"), P("2026-11-28T00:09:00+01:00"));
        A.Eq(1, st.Upcoming.Count);
        A.True(st.Upcoming[0].IsLastBoarding);
        A.Eq("00:15", ServiceTime.Hm(st.Upcoming[0].Time));
    }

    [Test]
    public static void PlusOneLegendOnlyBeforeMidnight()
    {
        var s = Repo.Fixture("normal");
        A.True(HomeStatusEngine.Compute(s, P("2026-11-27T23:49:00+01:00")).ShowsPlusOneLegend);
        A.False(HomeStatusEngine.Compute(s, P("2026-11-28T00:01:00+01:00")).ShowsPlusOneLegend);
        var am = Repo.Fixture("after-midnight");
        A.False(HomeStatusEngine.Compute(am, am.Now).ShowsPlusOneLegend);
    }

    [Test]
    public static void StaleDataIsFlaggedButStillComputed()
    {
        var s = Repo.Fixture("stale-data");
        var st = HomeStatusEngine.Compute(s, s.Now);
        A.True(st.IsStale && st.DataAgeMinutes == 20 && st.Mochi == MochiState.READY);
        A.False(HomeStatusEngine.Compute(s, s.Now, fetchedAt: s.Now).IsStale);
        var now = s.Now!.Value;
        A.False(HomeStatusEngine.Compute(s, now, now.AddSeconds(-600)).IsStale, "exactly 10 min: not yet");
        A.True(HomeStatusEngine.Compute(s, now, now.AddSeconds(-660)).IsStale);
    }

    [Test]
    public static void MissingNowIsUnknown()
    {
        var st = HomeStatusEngine.Compute(Repo.Fixture("normal"), null);
        A.Eq(MochiState.UNKNOWN, st.Mochi);
        A.Eq<UnknownReason?>(UnknownReason.NoData, st.Reason);
    }

    [Test]
    public static void CountdownAndStateUseTheSameClockWhenTimeAdvances()
    {
        var s = Repo.Fixture("normal");
        var t = P("2026-11-27T23:30:00+01:00");
        var end = P("2026-11-28T00:20:00+01:00");
        while (t <= end)
        {
            var st = HomeStatusEngine.Compute(s, t);
            if (st.RemainingMinutes is { } r) A.Eq(Rules.MochiState(r, false), st.Mochi, t.ToString("O"));
            else A.Eq(MochiState.MISSED, st.Mochi, t.ToString("O"));
            t = t.AddSeconds(20);
        }
    }

    [Test]
    public static void DemoClockRunsPausesAndResumes()
    {
        var b = P("2026-11-27T23:49:00+01:00");
        var real0 = P("2026-12-01T10:00:00Z");
        var c = DemoClock.Start(b, real0, paused: false);
        A.Eq(b.AddSeconds(90), c.Now(real0.AddSeconds(90)));
        c = c.Paused(real0.AddSeconds(90));
        A.True(c.IsPaused);
        A.Eq(b.AddSeconds(90), c.Now(real0.AddSeconds(500)));
        c = c.Resumed(real0.AddSeconds(500));
        A.Eq(b.AddSeconds(100), c.Now(real0.AddSeconds(510)));
        // The countdown decreases by one minute after one real minute.
        var s = Repo.Fixture("normal");
        var running = DemoClock.Start(b, real0, paused: false);
        A.Eq<int?>(18, HomeStatusEngine.Compute(s, running.Now(real0)).RemainingMinutes);
        A.Eq<int?>(17, HomeStatusEngine.Compute(s, running.Now(real0.AddSeconds(60))).RemainingMinutes);
    }

    [Test]
    public static void CountdownTexts()
    {
        var fr = Repo.L(AppLanguage.FR);
        var s = Repo.Fixture("normal");
        A.Eq(new Countdown("18", "min", fr.T("leaveIn")), Countdown.Of(HomeStatusEngine.Compute(s, s.Now), fr));
        A.Eq("+2", Countdown.Of(HomeStatusEngine.Compute(s, P("2026-11-28T00:09:00+01:00")), fr).Big);
        A.Eq("--", Countdown.Of(HomeStatusEngine.Compute(s, P("2026-11-28T00:17:00+01:00")), fr).Big);
        A.Null(Countdown.Detail(HomeStatusEngine.Compute(s, s.Now), fr));
        A.True(Countdown.Detail(HomeStatusEngine.Compute(s, P("2026-11-28T00:09:00+01:00")), fr)!.Contains("00:12"));
    }
}

public static class AnimationClockTests
{
    [Test]
    public static void StepsStayValidForRealEpochTimes()
    {
        // Regression of the first Android build ("Index -1 out of bounds for length 2", Int overflow).
        var now = Repo.Paris("2026-12-08T12:02:53+01:00").ToUnixTimeMilliseconds();
        foreach (var s in MochiStates.All)
            for (var k = 0; k < 50; k++)
            {
                var f = AnimationClock.MochiFrame(now + k * 97L, s.FramePeriod());
                A.True(f == 0 || f == 1, $"{s} {f}");
            }
        A.True(AnimationClock.Step(long.MaxValue, 250) >= 0);
        A.True(AnimationClock.Step(long.MinValue, 250) >= 0);
        var step = AnimationClock.Step(now, 250);
        A.True(step >= 0 && step < 24_000);
    }

    [Test]
    public static void MochiFramesAlternateEveryHalfPeriod()
    {
        const long t0 = 1_000_000_020_000L;
        foreach (var s in MochiStates.All)
        {
            var half = (long)(s.FramePeriod() * 500);
            var b = t0 - t0 % half;
            A.True(AnimationClock.MochiFrame(b, s.FramePeriod()) != AnimationClock.MochiFrame(b + half, s.FramePeriod()), s.Raw());
            A.Eq(AnimationClock.MochiFrame(b, s.FramePeriod()), AnimationClock.MochiFrame(b + 2 * half, s.FramePeriod()), s.Raw());
        }
        // Train: 24 steps of 250 ms = 6 s cycle.
        A.Eq(AnimationClock.Step(0, 250) % 24, AnimationClock.Step(6000, 250) % 24);
    }
}
