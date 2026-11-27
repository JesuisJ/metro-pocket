import Foundation

/// Mochi states (docs/DESIGN.md). Derived from data only, never set by hand.
public enum MochiState: String, Codable, CaseIterable, Sendable {
    case idle = "IDLE"
    case ready = "READY"
    case run = "RUN"
    case deadlinePassed = "DEADLINE_PASSED"
    case missed = "MISSED"
    case unknown = "UNKNOWN"

    /// 2-frame animation period in seconds (DESIGN.md "Mochi v2").
    public var framePeriod: Double {
        switch self {
        case .idle: return 1.6
        case .ready: return 0.9
        case .run: return 0.36
        case .deadlinePassed: return 0.8
        case .missed: return 1.3
        case .unknown: return 0.9
        }
    }
}

/// "Can I catch the next train?" badge. Separate from the recommended-departure margin.
public enum CatchStatus: String, Codable, CaseIterable, Sendable {
    case catchable  // Attrapable / Catchable
    case tight      // Juste / Tight
    case tooLate    // Trop tard / Too late
}

public enum Rules {
    /// Safety margin for the recommended departure (home countdown).
    public static let recommendedMarginMinutes = 5
    /// Separate margin used only for the next-departure badge.
    public static let catchMarginMinutes = 2
    /// Data older than this is flagged as stale.
    public static let staleAfterMinutes = 10
    public static let idleAboveMinutes = 30
    public static let runBelowMinutes = 10

    /// Recommended departure = route start − 5 min. The first walk is already inside the route start: no double count.
    public static func recommendedDeparture(for journey: Journey) -> Date {
        journey.departure.addingTimeInterval(TimeInterval(-recommendedMarginMinutes * 60))
    }

    /// Mochi state from the remaining whole minutes before the recommended departure.
    /// - Parameter routeHasLeft: now is strictly after the route start.
    public static func mochiState(remainingMinutes: Int, routeHasLeft: Bool) -> MochiState {
        if routeHasLeft { return .missed }
        if remainingMinutes < 0 { return .deadlinePassed }
        if remainingMinutes < runBelowMinutes { return .run }
        if remainingMinutes <= idleAboveMinutes { return .ready }
        return .idle
    }

    /// spare = minutes until the train − walk to the station.
    /// spare ≥ 2 → catchable, 0…1 → tight (walk == train time included), < 0 → too late.
    public static func catchStatus(inMinutes: Int, walkMinutes: Int) -> CatchStatus {
        let spare = inMinutes - walkMinutes
        if spare < 0 { return .tooLate }
        if spare < catchMarginMinutes { return .tight }
        return .catchable
    }

    public enum JourneyIssue: Equatable, Sendable {
        case empty
        case legEndsBeforeStart(index: Int)
        case gap(afterLeg: Int)              // next leg leaves before this one arrives (impossible transfer)
        case boundsMismatch                  // journey.departure/arrival differ from first/last leg
    }

    /// Checks that every leg and every transfer is actually possible.
    public static func validate(_ journey: Journey) -> JourneyIssue? {
        guard let first = journey.legs.first, let last = journey.legs.last else { return .empty }
        for (i, leg) in journey.legs.enumerated() where leg.arrival < leg.departure {
            return .legEndsBeforeStart(index: i)
        }
        for i in 0..<(journey.legs.count - 1) where journey.legs[i].arrival > journey.legs[i + 1].departure {
            return .gap(afterLeg: i)
        }
        if first.departure != journey.departure || last.arrival != journey.arrival { return .boundsMismatch }
        return nil
    }
}
