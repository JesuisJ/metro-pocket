import Foundation

/// Why no time can be asserted (Mochi UNKNOWN), or why MISSED could not be confirmed.
public enum UnknownReason: String, Sendable, Equatable {
    case noData, apiError, noRoute, locationDenied, transferInvalid, notLast
}

public struct UpcomingDeparture: Equatable, Sendable {
    public var time: Date
    public var inMinutes: Int
    public var catchStatus: CatchStatus
    /// This departure is the boarding of the last route home.
    public var isLastBoarding: Bool
}

/// Everything the Home / Route / Compact screens show. Computed from ONE scenario and ONE `now`,
/// so the countdown, the Mochi state and the badges can never disagree.
public struct HomeStatus: Equatable, Sendable {
    public var now: Date?
    public var source: DataSource
    public var fetchedAt: Date?
    public var mochi: MochiState
    public var reason: UnknownReason?
    /// nil whenever the route cannot be trusted (UNKNOWN): the UI then shows no time at all.
    public var journey: Journey?
    public var recommendedDeparture: Date?
    /// Whole minutes until the recommended departure (negative once it has passed). nil for MISSED / UNKNOWN.
    public var remainingMinutes: Int?
    public var nextDepartures: NextDepartures?
    public var upcoming: [UpcomingDeparture]
    public var isStale: Bool
    public var dataAgeMinutes: Int?

    public var isKnown: Bool { mochi != .unknown }
    /// Countdown and "Leave by" are only shown for IDLE/READY/RUN/DEADLINE_PASSED.
    public var showsCountdown: Bool { remainingMinutes != nil }
    public var routeStart: Date? { journey?.departure }
    public var lastBoarding: Date? { journey?.lastBoarding?.departure }
    public var arrival: Date? { journey?.arrival }

    /// "+1" rule relative to this status' own `now`.
    public func isNextDay(_ date: Date) -> Bool { ServiceTime.isNextDay(date, relativeTo: now) }
    /// Show the "+1 = next day" legend only when at least one shown time carries the tag.
    public var showsPlusOneLegend: Bool {
        guard let journey, now != nil else { return false }
        return [journey.departure, journey.arrival].contains(where: isNextDay)
    }
}

public enum HomeStatusEngine {
    public static func compute(_ scenario: TransitScenario, now: Date?, fetchedAt: Date? = nil) -> HomeStatus {
        let fetched = fetchedAt ?? scenario.fetchedAt
        var status = HomeStatus(now: now, source: scenario.source, fetchedAt: fetched, mochi: .unknown, reason: nil,
                                journey: nil, recommendedDeparture: nil, remainingMinutes: nil,
                                nextDepartures: nil, upcoming: [], isStale: false, dataAgeMinutes: nil)
        guard let now else { status.reason = .noData; return status }
        switch scenario.condition {
        case .ok: break
        case .noData: status.reason = .noData; return status
        case .apiError: status.reason = .apiError; return status
        case .noRoute: status.reason = .noRoute; return status
        case .locationDenied: status.reason = .locationDenied; return status
        }
        guard let journey = scenario.journey else { status.reason = .noRoute; return status }
        if Rules.validate(journey) != nil { status.reason = .transferInvalid; return status }

        if let fetched {
            let age = ServiceTime.wholeMinutes(from: fetched, to: now)
            status.dataAgeMinutes = max(0, age)
            status.isStale = age > Rules.staleAfterMinutes
        }

        let routeHasLeft = now > journey.departure
        if routeHasLeft && !journey.isLastOfService {
            // We cannot claim "last ride missed" without confirmation: unknown, ask for fresh data.
            status.reason = .notLast
            return status
        }
        status.journey = journey
        status.nextDepartures = scenario.nextDepartures
        if routeHasLeft {
            status.mochi = .missed
            return status
        }
        let recommended = Rules.recommendedDeparture(for: journey)
        let remaining = ServiceTime.wholeMinutes(from: now, to: recommended)
        status.recommendedDeparture = recommended
        status.remainingMinutes = remaining
        status.mochi = Rules.mochiState(remainingMinutes: remaining, routeHasLeft: false)

        if let deps = scenario.nextDepartures {
            let lastBoard = journey.lastBoarding?.departure
            status.upcoming = deps.times.filter { $0 > now }.sorted().prefix(2).map { t in
                let inMin = ServiceTime.wholeMinutes(from: now, to: t)
                return UpcomingDeparture(time: t, inMinutes: inMin,
                                         catchStatus: Rules.catchStatus(inMinutes: inMin, walkMinutes: deps.walkMinutes),
                                         isLastBoarding: t == lastBoard)
            }
        }
        return status
    }
}
