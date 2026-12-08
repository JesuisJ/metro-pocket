package io.github.jesuisj.metropocket.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.util.TimeZone

/** Europe/Paris time, midnight and DST (same cases as the Swift TimeTests). */
class TimeTest {
    @Test fun midnightCrossingCountdown() {
        assertEquals(18, ServiceTime.wholeMinutes(paris("2026-11-27T23:49:00+01:00"), paris("2026-11-28T00:07:00+01:00")))
    }

    @Test fun wholeMinutesRoundsTowardMinusInfinity() {
        val t = paris("2026-11-28T00:07:00+01:00")
        assertEquals(0, ServiceTime.wholeMinutes(t, t.plusSeconds(59)))
        assertEquals(-1, ServiceTime.wholeMinutes(t, t.minusSeconds(1)))
        assertEquals(-2, ServiceTime.wholeMinutes(t, t.minusSeconds(61)))
    }

    @Test fun displayIsParisTimeWhateverTheDeviceZone() {
        val saved = TimeZone.getDefault()
        try {
            TimeZone.setDefault(TimeZone.getTimeZone("Asia/Seoul"))
            assertEquals("23:49", ServiceTime.hm(paris("2026-11-27T22:49:00Z")))
            assertEquals("23:30", ServiceTime.hm(paris("2026-07-01T21:30:00Z"))) // summer, +02:00
        } finally {
            TimeZone.setDefault(saved)
        }
    }

    @Test fun plusOneRule() {
        val before = paris("2026-11-27T23:49:00+01:00"); val after = paris("2026-11-28T00:01:00+01:00")
        val t = paris("2026-11-28T00:07:00+01:00")
        assertTrue(ServiceTime.isNextDay(t, before))
        assertFalse(ServiceTime.isNextDay(t, after))
        assertFalse(ServiceTime.isNextDay(paris("2026-11-27T23:55:00+01:00"), before))
        assertFalse(ServiceTime.isNextDay(t, null))
    }

    @Test fun serviceDayRunsUntilFourAM() {
        assertEquals(LocalDate.of(2026, 11, 27), ServiceTime.serviceDay(paris("2026-11-28T00:46:00+01:00")))
        assertEquals(LocalDate.of(2026, 11, 28), ServiceTime.serviceDay(paris("2026-11-28T04:00:00+01:00")))
    }

    @Test fun dstSpringJourneyLastsRealMinutes() {
        val j = Repo.fixture("dst-spring").journey!!
        assertEquals("01:50", ServiceTime.hm(j.departure))
        assertEquals("03:16", ServiceTime.hm(j.arrival))
        assertEquals(26, j.durationMinutes) // not 86: the clock jumped from 02:00 to 03:00
        assertEquals(15, j.legs[1].durationMinutes)
        assertEquals(1, ServiceTime.utcOffsetHours(j.departure))
        assertEquals(2, ServiceTime.utcOffsetHours(j.arrival))
    }

    @Test fun dstAutumnJourneyArrivesBeforeItLeavesOnTheWallClock() {
        val s = Repo.fixture("dst-autumn")
        val j = s.journey!!
        assertEquals("02:50", ServiceTime.hm(j.departure))
        assertEquals("02:15", ServiceTime.hm(j.arrival))
        assertEquals(25, j.durationMinutes) // not −35 and not 85
        assertNull(Rules.validate(j))
        assertFalse(ServiceTime.isNextDay(j.arrival, s.now))
        // 02:05 CET is after 02:50 CEST: the route has left although 02:05 < 02:50 on the wall clock.
        assertEquals(MochiState.MISSED, HomeStatusEngine.compute(s, paris("2026-10-25T02:05:00+01:00")).mochi)
    }

    @Test fun dstAutumnRepeatedWallTimesAreDistinctDepartures() {
        val times = Repo.fixture("dst-autumn").nextDepartures!!.times
        assertEquals("02:25", ServiceTime.hm(times[0]))
        assertEquals("02:25", ServiceTime.hm(times[2]))
        assertEquals(3600L, times[2].epochSecond - times[0].epochSecond)
    }

    @Test fun parserAcceptsFractionalSecondsAndRejectsGarbage() {
        assertNotNull(ServiceTime.parseIso("2026-11-27T23:49:00.000+01:00"))
        assertNotNull(ServiceTime.parseIso("2026-11-27T22:49:00Z"))
        assertNull(ServiceTime.parseIso("23:49"))
        assertNull(ServiceTime.parseIso("2026-11-27T23:49:00")) // no offset: ambiguous, rejected
        assertNull(ServiceTime.parseIso("2026-13-27T23:49:00+01:00"))
    }
}
