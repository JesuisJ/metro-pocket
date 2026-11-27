import Foundation
import Testing
@testable import MetroPocketCore

@Suite("Europe/Paris time, midnight and DST")
struct TimeTests {
    @Test func midnightCrossingCountdown() {
        // 23:49 → 00:07 = 18 min (prototype check)
        #expect(ServiceTime.wholeMinutes(from: paris("2026-11-27T23:49:00+01:00"), to: paris("2026-11-28T00:07:00+01:00")) == 18)
    }

    @Test func wholeMinutesRoundsTowardMinusInfinity() {
        let t = paris("2026-11-28T00:07:00+01:00")
        #expect(ServiceTime.wholeMinutes(from: t, to: t.addingTimeInterval(59)) == 0)
        #expect(ServiceTime.wholeMinutes(from: t, to: t.addingTimeInterval(-1)) == -1)
        #expect(ServiceTime.wholeMinutes(from: t, to: t.addingTimeInterval(-61)) == -2)
    }

    @Test func displayIsParisTimeWhateverTheUTCInput() {
        #expect(ServiceTime.hm(paris("2026-11-27T22:49:00Z")) == "23:49")
        #expect(ServiceTime.hm(paris("2026-07-01T21:30:00Z")) == "23:30") // summer, +02:00
    }

    @Test func plusOneRule() {
        let before = paris("2026-11-27T23:49:00+01:00"), after = paris("2026-11-28T00:01:00+01:00")
        let t = paris("2026-11-28T00:07:00+01:00")
        #expect(ServiceTime.isNextDay(t, relativeTo: before))
        #expect(!ServiceTime.isNextDay(t, relativeTo: after))
        #expect(!ServiceTime.isNextDay(paris("2026-11-27T23:55:00+01:00"), relativeTo: before))
        #expect(!ServiceTime.isNextDay(t, relativeTo: nil))
    }

    @Test func serviceDayRunsUntilFourAM() {
        let late = ServiceTime.serviceDay(for: paris("2026-11-28T00:46:00+01:00"))
        #expect(late.day == 27 && late.month == 11)
        let morning = ServiceTime.serviceDay(for: paris("2026-11-28T04:00:00+01:00"))
        #expect(morning.day == 28)
    }

    @Test func dstSpringJourneyLastsRealMinutes() throws {
        let s = try MockTransitDataProvider.loadFixture("dst-spring")
        let j = try #require(s.journey)
        #expect(ServiceTime.hm(j.departure) == "01:50" && ServiceTime.hm(j.arrival) == "03:16")
        #expect(j.durationMinutes == 26) // not 86: the clock jumped from 02:00 to 03:00
        #expect(j.legs[1].durationMinutes == 15)
        #expect(ServiceTime.utcOffsetHours(at: j.departure) == 1)
        #expect(ServiceTime.utcOffsetHours(at: j.arrival) == 2)
    }

    @Test func dstAutumnJourneyArrivesBeforeItLeavesOnTheWallClock() throws {
        let s = try MockTransitDataProvider.loadFixture("dst-autumn")
        let j = try #require(s.journey)
        #expect(ServiceTime.hm(j.departure) == "02:50" && ServiceTime.hm(j.arrival) == "02:15")
        #expect(j.durationMinutes == 25) // not −35 and not 85
        #expect(Rules.validate(j) == nil)
        // Same calendar day: no +1 on the 02:15 arrival
        #expect(!ServiceTime.isNextDay(j.arrival, relativeTo: s.now))
        // 02:05 CET is after 02:50 CEST: the route has left (MISSED) although 02:05 < 02:50 on the wall clock
        let st = HomeStatusEngine.compute(s, now: paris("2026-10-25T02:05:00+01:00"))
        #expect(st.mochi == .missed)
    }

    @Test func dstAutumnRepeatedWallTimesAreDistinctDepartures() throws {
        let s = try MockTransitDataProvider.loadFixture("dst-autumn")
        let times = try #require(s.nextDepartures).times
        #expect(ServiceTime.hm(times[0]) == "02:25" && ServiceTime.hm(times[2]) == "02:25")
        #expect(times[2].timeIntervalSince(times[0]) == 3600)
    }

    @Test func parserAcceptsFractionalSecondsAndRejectsGarbage() {
        #expect(ServiceTime.parseISO("2026-11-27T23:49:00.000+01:00") != nil)
        #expect(ServiceTime.parseISO("23:49") == nil)
    }
}
