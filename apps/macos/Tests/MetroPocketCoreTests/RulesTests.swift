import Foundation
import Testing
@testable import MetroPocketCore

@Suite("Departure, Mochi and catch rules (#12)")
struct RulesTests {
    @Test(arguments: [
        (31, MochiState.idle), (30, .ready), (10, .ready), (9, .run), (0, .run), (-1, .deadlinePassed), (-30, .deadlinePassed),
    ])
    func mochiBoundaries(remaining: Int, expected: MochiState) {
        #expect(Rules.mochiState(remainingMinutes: remaining, routeHasLeft: false) == expected)
    }

    @Test func routeLeftIsMissedWhateverTheCountdown() {
        #expect(Rules.mochiState(remainingMinutes: 50, routeHasLeft: true) == .missed)
        #expect(Rules.mochiState(remainingMinutes: -6, routeHasLeft: true) == .missed)
    }

    @Test(arguments: [
        // (minutes until train, walk, expected) — walk 3 like the DEMO
        (5, 3, CatchStatus.catchable), (4, 3, .tight), (3, 3, .tight), (2, 3, .tooLate), (0, 0, .tight), (12, 3, .catchable),
    ])
    func catchBoundaries(inMin: Int, walk: Int, expected: CatchStatus) {
        #expect(Rules.catchStatus(inMinutes: inMin, walkMinutes: walk) == expected)
    }

    @Test func marginsAreSeparate() {
        #expect(Rules.recommendedMarginMinutes == 5)
        #expect(Rules.catchMarginMinutes == 2)
        #expect(Rules.recommendedMarginMinutes != Rules.catchMarginMinutes)
    }

    @Test func recommendedIsRouteStartMinusFiveWithoutDoubleCountingWalk() throws {
        let j = try #require(try MockTransitDataProvider.loadFixture("normal").journey)
        let rec = Rules.recommendedDeparture(for: j)
        #expect(ServiceTime.hm(rec) == "00:07")
        #expect(ServiceTime.wholeMinutes(from: rec, to: j.departure) == 5)
        // Route start already includes the 3-min first walk: 00:12 = M6 boarding 00:15 − 3. Not 00:04.
        #expect(ServiceTime.hm(j.departure) == "00:12")
        #expect(ServiceTime.hm(try #require(j.lastBoarding).departure) == "00:15")
        #expect(ServiceTime.hm(rec) != "00:04")
    }

    @Test func recommendedAndLastBoardingAreDifferentTimes() throws {
        let s = try MockTransitDataProvider.loadFixture("normal")
        let st = HomeStatusEngine.compute(s, now: paris("2026-11-27T23:49:00+01:00"))
        let rec = try #require(st.recommendedDeparture), board = try #require(st.lastBoarding), start = try #require(st.routeStart)
        #expect(rec < start && start < board)
        #expect(Set([ServiceTime.hm(rec), ServiceTime.hm(start), ServiceTime.hm(board)]) == ["00:07", "00:12", "00:15"])
    }

    @Test func journeyTotals() throws {
        let j = try #require(try MockTransitDataProvider.loadFixture("normal").journey)
        #expect(j.durationMinutes == 34)
        #expect(j.transferCount == 1)
        #expect(j.walkingMinutes == 13) // 3 + 4 (transfer walk) + 6
        #expect(j.lastBoarding?.line == "M6")
    }

    @Test func impossibleTransferIsDetected() throws {
        let j = try #require(try MockTransitDataProvider.loadFixture("transfer-fail").journey)
        #expect(Rules.validate(j) == .gap(afterLeg: 2))
    }

    @Test func emptyAndReversedLegsAreDetected() throws {
        var j = try #require(try MockTransitDataProvider.loadFixture("normal").journey)
        var e = j; e.legs = []
        #expect(Rules.validate(e) == .empty)
        j.legs[1].arrival = j.legs[1].departure.addingTimeInterval(-60)
        #expect(Rules.validate(j) == .legEndsBeforeStart(index: 1))
    }
}

@Suite("HomeStatus from fixtures — same data, same clock")
struct HomeStatusTests {
    /// Every checkpoint of every fixture: Mochi, countdown, recommended time, +1, next badge.
    @Test(arguments: MockTransitDataProvider.fixtureNames)
    func checkpoints(name: String) throws {
        let s = try MockTransitDataProvider.loadFixture(name)
        for cp in try #require(s.checkpoints) {
            let st = HomeStatusEngine.compute(s, now: cp.now, fetchedAt: cp.fetchedAt ?? cp.now)
            let at = cp.now.map(ServiceTime.hm) ?? "nil"
            #expect(st.mochi == cp.mochi, "\(name) @\(at)")
            #expect(st.remainingMinutes == cp.remainingMinutes, "\(name) @\(at)")
            #expect(st.recommendedDeparture.map(ServiceTime.hm) == cp.recommendedDeparture, "\(name) @\(at)")
            #expect((st.recommendedDeparture.map(st.isNextDay) ?? false) == cp.recommendedNextDay, "\(name) @\(at)")
            #expect(st.isStale == (cp.stale ?? false), "\(name) @\(at)")
            let first = st.upcoming.first
            #expect(first?.inMinutes == cp.next?.inMinutes, "\(name) @\(at)")
            #expect(first?.catchStatus == cp.next?.catch, "\(name) @\(at)")
        }
    }

    @Test func allSixMochiStatesAreReachableFromDemoScenarios() throws {
        var seen = Set<MochiState>()
        for sc in DemoScenario.mochiStates {
            let snap = try MockTransitDataProvider(scenario: sc).loadSnapshot()
            let st = HomeStatusEngine.compute(snap, now: snap.now)
            #expect(st.mochi.rawValue == sc.id)
            seen.insert(st.mochi)
        }
        #expect(seen == Set(MochiState.allCases))
    }

    @Test(arguments: ["unknown", "no-route", "permission-denied", "api-error", "transfer-fail"])
    func unknownNeverExposesATime(name: String) throws {
        let s = try MockTransitDataProvider.loadFixture(name)
        let st = HomeStatusEngine.compute(s, now: s.now)
        #expect(st.mochi == .unknown)
        #expect(st.reason != nil)
        #expect(st.journey == nil && st.recommendedDeparture == nil && st.remainingMinutes == nil)
        #expect(st.routeStart == nil && st.lastBoarding == nil && st.arrival == nil)
        #expect(st.upcoming.isEmpty && !st.showsCountdown && !st.showsPlusOneLegend)
    }

    @Test func reasonsAreDistinct() throws {
        let expected: [String: UnknownReason] = ["unknown": .noData, "no-route": .noRoute, "permission-denied": .locationDenied,
                                                 "api-error": .apiError, "transfer-fail": .transferInvalid]
        for (name, reason) in expected {
            let s = try MockTransitDataProvider.loadFixture(name)
            #expect(HomeStatusEngine.compute(s, now: s.now).reason == reason, "\(name)")
        }
    }

    @Test func missedOnlyWhenLastRideIsConfirmed() throws {
        var s = try MockTransitDataProvider.loadFixture("normal")
        let after = paris("2026-11-28T00:13:00+01:00")
        #expect(HomeStatusEngine.compute(s, now: after).mochi == .missed)
        s.journey?.isLastOfService = false
        let st = HomeStatusEngine.compute(s, now: after)
        #expect(st.mochi == .unknown && st.reason == .notLast)
    }

    @Test func missedKeepsTheRouteButNoCountdownOrNextTrain() throws {
        let s = try MockTransitDataProvider.loadFixture("normal")
        let st = HomeStatusEngine.compute(s, now: paris("2026-11-28T00:17:00+01:00"))
        #expect(st.mochi == .missed)
        #expect(st.journey != nil)            // shown struck through
        #expect(st.remainingMinutes == nil && st.recommendedDeparture == nil && st.upcoming.isEmpty)
    }

    @Test func lastBoardingIsFlaggedInUpcoming() throws {
        let s = try MockTransitDataProvider.loadFixture("normal")
        let st = HomeStatusEngine.compute(s, now: paris("2026-11-28T00:09:00+01:00"))
        #expect(st.upcoming.count == 1)
        #expect(st.upcoming.first?.isLastBoarding == true)
        #expect(ServiceTime.hm(st.upcoming[0].time) == "00:15")
    }

    @Test func plusOneLegendOnlyBeforeMidnight() throws {
        let s = try MockTransitDataProvider.loadFixture("normal")
        #expect(HomeStatusEngine.compute(s, now: paris("2026-11-27T23:49:00+01:00")).showsPlusOneLegend)
        #expect(!HomeStatusEngine.compute(s, now: paris("2026-11-28T00:01:00+01:00")).showsPlusOneLegend)
        let am = try MockTransitDataProvider.loadFixture("after-midnight")
        #expect(!HomeStatusEngine.compute(am, now: am.now).showsPlusOneLegend)
    }

    @Test func staleDataIsFlaggedButStillComputed() throws {
        let s = try MockTransitDataProvider.loadFixture("stale-data")
        let st = HomeStatusEngine.compute(s, now: s.now)
        #expect(st.isStale && st.dataAgeMinutes == 20 && st.mochi == .ready)
        #expect(!HomeStatusEngine.compute(s, now: s.now, fetchedAt: s.now).isStale)
        // exactly 10 min is not stale yet, 11 is
        let now = try #require(s.now)
        #expect(!HomeStatusEngine.compute(s, now: now, fetchedAt: now.addingTimeInterval(-600)).isStale)
        #expect(HomeStatusEngine.compute(s, now: now, fetchedAt: now.addingTimeInterval(-660)).isStale)
    }

    @Test func countdownAndStateUseTheSameClockWhenTimeAdvances() throws {
        // Simulate the running DEMO clock minute by minute from 23:30 to 00:20: state always matches the countdown.
        let s = try MockTransitDataProvider.loadFixture("normal")
        var t = paris("2026-11-27T23:30:00+01:00")
        let end = paris("2026-11-28T00:20:00+01:00")
        while t <= end {
            let st = HomeStatusEngine.compute(s, now: t)
            if let r = st.remainingMinutes {
                #expect(st.mochi == Rules.mochiState(remainingMinutes: r, routeHasLeft: false))
            } else {
                #expect(st.mochi == .missed)
            }
            t = t.addingTimeInterval(20)
        }
    }
}
