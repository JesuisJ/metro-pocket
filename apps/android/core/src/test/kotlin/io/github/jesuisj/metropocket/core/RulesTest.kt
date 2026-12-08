package io.github.jesuisj.metropocket.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Departure, Mochi and catch rules (#12). Same cases as the Swift RulesTests / HomeStatusTests. */
class RulesTest {
    @Test fun mochiBoundaries() {
        val cases = listOf(31 to MochiState.IDLE, 30 to MochiState.READY, 10 to MochiState.READY, 9 to MochiState.RUN,
            0 to MochiState.RUN, -1 to MochiState.DEADLINE_PASSED, -30 to MochiState.DEADLINE_PASSED)
        for ((r, e) in cases) assertEquals("$r", e, Rules.mochiState(r, routeHasLeft = false))
    }

    @Test fun routeLeftIsMissedWhateverTheCountdown() {
        assertEquals(MochiState.MISSED, Rules.mochiState(50, routeHasLeft = true))
        assertEquals(MochiState.MISSED, Rules.mochiState(-6, routeHasLeft = true))
    }

    @Test fun catchBoundaries() {
        val cases = listOf(Triple(5, 3, CatchStatus.CATCHABLE), Triple(4, 3, CatchStatus.TIGHT), Triple(3, 3, CatchStatus.TIGHT),
            Triple(2, 3, CatchStatus.TOO_LATE), Triple(0, 0, CatchStatus.TIGHT), Triple(12, 3, CatchStatus.CATCHABLE))
        for ((inMin, walk, e) in cases) assertEquals("$inMin/$walk", e, Rules.catchStatus(inMin, walk))
    }

    @Test fun marginsAreSeparate() {
        assertEquals(5, Rules.RECOMMENDED_MARGIN_MINUTES)
        assertEquals(2, Rules.CATCH_MARGIN_MINUTES)
    }

    @Test fun recommendedIsRouteStartMinusFiveWithoutDoubleCountingWalk() {
        val j = Repo.fixture("normal").journey!!
        val rec = Rules.recommendedDeparture(j)
        assertEquals("00:07", ServiceTime.hm(rec))
        assertEquals(5, ServiceTime.wholeMinutes(rec, j.departure))
        assertEquals("00:12", ServiceTime.hm(j.departure))
        assertEquals("00:15", ServiceTime.hm(j.lastBoarding!!.departure))
        assertNotEquals("00:04", ServiceTime.hm(rec))
    }

    @Test fun recommendedAndLastBoardingAreDifferentTimes() {
        val st = HomeStatusEngine.compute(Repo.fixture("normal"), paris("2026-11-27T23:49:00+01:00"))
        val rec = st.recommendedDeparture!!; val start = st.routeStart!!; val board = st.lastBoarding!!
        assertTrue(rec < start && start < board)
        assertEquals(setOf("00:07", "00:12", "00:15"), setOf(rec, start, board).map(ServiceTime::hm).toSet())
    }

    @Test fun journeyTotals() {
        val j = Repo.fixture("normal").journey!!
        assertEquals(34, j.durationMinutes)
        assertEquals(1, j.transferCount)
        assertEquals(13, j.walkingMinutes) // 3 + 4 (transfer walk) + 6
        assertEquals("M6", j.lastBoarding?.line)
    }

    @Test fun impossibleTransferIsDetected() {
        assertEquals(Rules.JourneyIssue.Gap(2), Rules.validate(Repo.fixture("transfer-fail").journey!!))
    }

    @Test fun emptyAndReversedLegsAreDetected() {
        val j = Repo.fixture("normal").journey!!
        assertEquals(Rules.JourneyIssue.Empty, Rules.validate(j.copy(legs = emptyList())))
        val legs = j.legs.toMutableList()
        legs[1] = legs[1].copy(arrival = legs[1].departure.minusSeconds(60))
        assertEquals(Rules.JourneyIssue.LegEndsBeforeStart(1), Rules.validate(j.copy(legs = legs)))
        assertEquals(Rules.JourneyIssue.BoundsMismatch, Rules.validate(j.copy(departure = j.departure.minusSeconds(60))))
    }
}

class HomeStatusTest {
    /** Every checkpoint of every fixture: Mochi, countdown, recommended time, +1, stale, next badge. */
    @Test fun allFixtureCheckpoints() {
        var checked = 0
        for (name in MockTransitDataProvider.fixtureNames) {
            val s = Repo.fixture(name)
            for (cp in s.checkpoints) {
                val st = HomeStatusEngine.compute(s, cp.now, cp.fetchedAt ?: cp.now)
                val at = "$name @${cp.now?.let(ServiceTime::hm)}"
                assertEquals(at, cp.mochi, st.mochi)
                assertEquals(at, cp.remainingMinutes, st.remainingMinutes)
                assertEquals(at, cp.recommendedDeparture, st.recommendedDeparture?.let(ServiceTime::hm))
                assertEquals(at, cp.recommendedNextDay, st.recommendedDeparture?.let(st::isNextDay) ?: false)
                assertEquals(at, cp.stale ?: false, st.isStale)
                assertEquals(at, cp.nextInMinutes, st.upcoming.firstOrNull()?.inMinutes)
                assertEquals(at, cp.nextCatch, st.upcoming.firstOrNull()?.catchStatus)
                checked++
            }
        }
        assertTrue("checkpoints checked: $checked", checked >= 20)
    }

    @Test fun allSixMochiStatesAreReachableFromDemoScenarios() {
        val seen = HashSet<MochiState>()
        for (sc in DemoScenario.mochiStates) {
            val snap = MockTransitDataProvider(Repo.reader, sc).loadSnapshot()
            val st = HomeStatusEngine.compute(snap, snap.now)
            assertEquals(sc.id, st.mochi.raw)
            seen.add(st.mochi)
        }
        assertEquals(MochiState.entries.toSet(), seen)
    }

    @Test fun unknownNeverExposesATime() {
        for (name in listOf("unknown", "no-route", "permission-denied", "api-error", "transfer-fail")) {
            val s = Repo.fixture(name)
            val st = HomeStatusEngine.compute(s, s.now)
            assertEquals(name, MochiState.UNKNOWN, st.mochi)
            assertNotNull(name, st.reason)
            assertTrue(name, st.journey == null && st.recommendedDeparture == null && st.remainingMinutes == null)
            assertTrue(name, st.routeStart == null && st.lastBoarding == null && st.arrival == null)
            assertTrue(name, st.upcoming.isEmpty() && !st.showsCountdown && !st.showsPlusOneLegend)
        }
    }

    @Test fun reasonsAreDistinct() {
        val expected = mapOf("unknown" to UnknownReason.NO_DATA, "no-route" to UnknownReason.NO_ROUTE,
            "permission-denied" to UnknownReason.LOCATION_DENIED, "api-error" to UnknownReason.API_ERROR,
            "transfer-fail" to UnknownReason.TRANSFER_INVALID)
        for ((name, reason) in expected) {
            val s = Repo.fixture(name)
            assertEquals(name, reason, HomeStatusEngine.compute(s, s.now).reason)
        }
    }

    @Test fun missedOnlyWhenLastRideIsConfirmed() {
        val s = Repo.fixture("normal")
        val after = paris("2026-11-28T00:13:00+01:00")
        assertEquals(MochiState.MISSED, HomeStatusEngine.compute(s, after).mochi)
        val notLast = s.copy(journey = s.journey!!.copy(isLastOfService = false))
        val st = HomeStatusEngine.compute(notLast, after)
        assertEquals(MochiState.UNKNOWN, st.mochi)
        assertEquals(UnknownReason.NOT_LAST, st.reason)
    }

    @Test fun missedKeepsTheRouteButNoCountdownOrNextTrain() {
        val st = HomeStatusEngine.compute(Repo.fixture("normal"), paris("2026-11-28T00:17:00+01:00"))
        assertEquals(MochiState.MISSED, st.mochi)
        assertNotNull(st.journey)
        assertTrue(st.remainingMinutes == null && st.recommendedDeparture == null && st.upcoming.isEmpty())
    }

    @Test fun lastBoardingIsFlaggedInUpcoming() {
        val st = HomeStatusEngine.compute(Repo.fixture("normal"), paris("2026-11-28T00:09:00+01:00"))
        assertEquals(1, st.upcoming.size)
        assertTrue(st.upcoming[0].isLastBoarding)
        assertEquals("00:15", ServiceTime.hm(st.upcoming[0].time))
    }

    @Test fun plusOneLegendOnlyBeforeMidnight() {
        val s = Repo.fixture("normal")
        assertTrue(HomeStatusEngine.compute(s, paris("2026-11-27T23:49:00+01:00")).showsPlusOneLegend)
        assertFalse(HomeStatusEngine.compute(s, paris("2026-11-28T00:01:00+01:00")).showsPlusOneLegend)
        val am = Repo.fixture("after-midnight")
        assertFalse(HomeStatusEngine.compute(am, am.now).showsPlusOneLegend)
    }

    @Test fun staleDataIsFlaggedButStillComputed() {
        val s = Repo.fixture("stale-data")
        val st = HomeStatusEngine.compute(s, s.now)
        assertTrue(st.isStale && st.dataAgeMinutes == 20 && st.mochi == MochiState.READY)
        assertFalse(HomeStatusEngine.compute(s, s.now, fetchedAt = s.now).isStale)
        val now = s.now!!
        assertFalse(HomeStatusEngine.compute(s, now, now.minusSeconds(600)).isStale) // exactly 10 min: not yet
        assertTrue(HomeStatusEngine.compute(s, now, now.minusSeconds(660)).isStale)
    }

    @Test fun missingNowIsUnknown() {
        val st = HomeStatusEngine.compute(Repo.fixture("normal"), null)
        assertEquals(MochiState.UNKNOWN, st.mochi)
        assertEquals(UnknownReason.NO_DATA, st.reason)
    }

    @Test fun countdownAndStateUseTheSameClockWhenTimeAdvances() {
        val s = Repo.fixture("normal")
        var t = paris("2026-11-27T23:30:00+01:00")
        val end = paris("2026-11-28T00:20:00+01:00")
        while (t <= end) {
            val st = HomeStatusEngine.compute(s, t)
            val r = st.remainingMinutes
            if (r != null) assertEquals(Rules.mochiState(r, false), st.mochi) else assertEquals(MochiState.MISSED, st.mochi)
            t = t.plusSeconds(20)
        }
    }

    @Test fun demoClockRunsPausesAndResumes() {
        val base = paris("2026-11-27T23:49:00+01:00")
        val real0 = paris("2026-12-01T10:00:00Z")
        var c = DemoClock.start(base, real0, paused = false)
        assertEquals(base.plusSeconds(90), c.now(real0.plusSeconds(90)))
        c = c.paused(real0.plusSeconds(90))
        assertTrue(c.isPaused)
        assertEquals(base.plusSeconds(90), c.now(real0.plusSeconds(500)))
        c = c.resumed(real0.plusSeconds(500))
        assertEquals(base.plusSeconds(100), c.now(real0.plusSeconds(510)))
        // The countdown decreases by one minute after one real minute.
        val s = Repo.fixture("normal")
        val running = DemoClock.start(base, real0, paused = false)
        val r0 = HomeStatusEngine.compute(s, running.now(real0)).remainingMinutes!!
        val r1 = HomeStatusEngine.compute(s, running.now(real0.plusSeconds(60))).remainingMinutes!!
        assertEquals(18, r0)
        assertEquals(17, r1)
    }

    @Test fun countdownTexts() {
        val fr = Repo.l10n(AppLanguage.FR)
        val s = Repo.fixture("normal")
        assertEquals(Countdown("18", "min", fr.t("leaveIn")), Countdown.of(HomeStatusEngine.compute(s, s.now), fr))
        val late = Countdown.of(HomeStatusEngine.compute(s, paris("2026-11-28T00:09:00+01:00")), fr)
        assertEquals("+2", late.big)
        assertEquals("--", Countdown.of(HomeStatusEngine.compute(s, paris("2026-11-28T00:17:00+01:00")), fr).big)
        assertNull(Countdown.detail(HomeStatusEngine.compute(s, s.now), fr))
        assertTrue(Countdown.detail(HomeStatusEngine.compute(s, paris("2026-11-28T00:09:00+01:00")), fr)!!.contains("00:12"))
    }
}

class AnimationClockTest {
    @Test fun stepsStayValidForRealEpochTimes() {
        // Regression: the first Android build crashed with "Index -1 out of bounds for length 2" (Int overflow).
        val now = paris("2026-12-08T12:02:53+01:00").toEpochMilli()
        for (s in MochiState.entries) {
            for (k in 0 until 50) {
                val f = AnimationClock.mochiFrame(now + k * 97L, s.framePeriod)
                assertTrue("$s $f", f == 0 || f == 1)
            }
        }
        assertTrue(AnimationClock.step(Long.MAX_VALUE, 250) >= 0)
        assertTrue(AnimationClock.step(now, 250) in 0 until 24_000)
    }

    @Test fun mochiFramesAlternateEveryHalfPeriod() {
        val t0 = 1_000_000_020_000L // multiple of 360 ms and 900 ms half periods' common base not required
        for (s in MochiState.entries) {
            val half = (s.framePeriod * 500).toLong()
            val base = t0 - t0 % half
            assertNotEquals(s.raw, AnimationClock.mochiFrame(base, s.framePeriod), AnimationClock.mochiFrame(base + half, s.framePeriod))
            assertEquals(s.raw, AnimationClock.mochiFrame(base, s.framePeriod), AnimationClock.mochiFrame(base + 2 * half, s.framePeriod))
        }
        // Train: 24 steps of 250 ms = 6 s cycle.
        assertEquals(AnimationClock.step(0, 250) % 24, AnimationClock.step(6000, 250) % 24)
    }
}
