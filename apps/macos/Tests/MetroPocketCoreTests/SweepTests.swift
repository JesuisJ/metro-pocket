import Foundation
import Testing
@testable import MetroPocketCore

/// TASK 011-B: dense sweep (every fixture, every minute from −60 to +90 around its "now") compared line by
/// line with shared/expected/sweep.txt, which is produced by the independent Python reference
/// (scripts/reference-sweep.py, standard library only). The same file is checked by the Kotlin, C and C# cores.
struct SweepTests {
    static func text() throws -> String {
        let utc = DateFormatter()
        utc.locale = Locale(identifier: "en_US_POSIX")
        utc.timeZone = TimeZone(identifier: "UTC")
        utc.dateFormat = "yyyy-MM-dd'T'HH:mm'Z'"
        var out = ""
        for name in MockTransitDataProvider.fixtureNames {
            let s = try MockTransitDataProvider.loadFixture(name)
            guard let now = s.now else { continue }
            for m in -60...90 {
                let t = now.addingTimeInterval(Double(m) * 60)
                let st = HomeStatusEngine.compute(s, now: t, fetchedAt: t)
                func tag(_ d: Date) -> String { ServiceTime.hm(d) + (st.isNextDay(d) ? "+1" : "") }
                let next = st.upcoming.first.map {
                    "\(ServiceTime.hm($0.time))/\($0.inMinutes)/\($0.catchStatus.rawValue)/\($0.isLastBoarding ? "last" : "")"
                } ?? "-"
                let day = ServiceTime.serviceDay(for: t)
                let cols: [String] = [
                    name, utc.string(from: t), ServiceTime.hm(t), st.mochi.rawValue, st.reason?.rawValue ?? "-",
                    st.remainingMinutes.map(String.init) ?? "-", st.recommendedDeparture.map(tag) ?? "-",
                    st.routeStart.map(ServiceTime.hm) ?? "-", st.arrival.map(tag) ?? "-", next,
                    st.showsPlusOneLegend ? "legend" : "",
                    String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0),
                ]
                out += cols.joined(separator: "|") + "\n"
            }
        }
        return out
    }

    @Test func sweepMatchesIndependentReference() throws {
        let mine = try Self.text().split(separator: "\n", omittingEmptySubsequences: false)
        let expected = try String(contentsOf: Repo.url("shared/expected/sweep.txt"), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
        if let out = ProcessInfo.processInfo.environment["MP_SWEEP_OUT"] {
            try mine.joined(separator: "\n").write(toFile: out, atomically: true, encoding: .utf8)
        }
        #expect(mine.count == expected.count, "line count \(mine.count) vs \(expected.count)")
        var diffs = 0
        for (i, (a, b)) in zip(mine, expected).enumerated() where a != b {
            diffs += 1
            if diffs <= 10 { Issue.record("line \(i + 1)\n  swift:     \(a)\n  reference: \(b)") }
        }
        #expect(diffs == 0, "\(diffs) lines differ from shared/expected/sweep.txt")
        #expect(mine.count > 1300)
    }
}
