import Foundation

/// Where the data came from. `.demo` must always be shown with a DEMO badge (no setting hides it).
public enum DataSource: String, Codable, Sendable {
    case demo
    case prim
}

/// Provider-level condition (shared contract `condition`). Anything but `.ok` → Mochi UNKNOWN, no time asserted.
public enum DataCondition: String, Codable, Sendable {
    case ok
    case noData
    case apiError
    case noRoute
    case locationDenied
}

public struct Place: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case origin, stop, home }
    public var kind: Kind
    public var name: String?

    public init(kind: Kind, name: String? = nil) {
        self.kind = kind
        self.name = name
    }
}

public enum LegMode: String, Codable, Sendable, CaseIterable {
    case walk, metro, rer, bus, tram, train, transfer

    /// Public-transport legs (the ones you board).
    public var isTransit: Bool {
        switch self {
        case .metro, .rer, .bus, .tram, .train: return true
        case .walk, .transfer: return false
        }
    }
}

public struct Leg: Codable, Equatable, Sendable {
    public var mode: LegMode
    public var line: String?
    public var direction: String?
    public var from: Place
    public var to: Place
    public var departure: Date
    public var arrival: Date
    public var stops: Int?
    public var distanceMeters: Int?
    public var walkMinutes: Int?
    public var waitMinutes: Int?

    public init(mode: LegMode, line: String? = nil, direction: String? = nil, from: Place, to: Place,
                departure: Date, arrival: Date, stops: Int? = nil, distanceMeters: Int? = nil,
                walkMinutes: Int? = nil, waitMinutes: Int? = nil) {
        self.mode = mode
        self.line = line
        self.direction = direction
        self.from = from
        self.to = to
        self.departure = departure
        self.arrival = arrival
        self.stops = stops
        self.distanceMeters = distanceMeters
        self.walkMinutes = walkMinutes
        self.waitMinutes = waitMinutes
    }

    /// Real elapsed minutes (DST-safe: computed from absolute instants).
    public var durationMinutes: Int { ServiceTime.wholeMinutes(from: departure, to: arrival) }
}

public struct Journey: Codable, Equatable, Sendable {
    /// Route start. The first walk is already included, so the margin is subtracted only once.
    public var departure: Date
    public var arrival: Date
    /// True only when the provider confirmed there is no later route home.
    public var isLastOfService: Bool
    public var realtime: Bool
    public var legs: [Leg]

    public init(departure: Date, arrival: Date, isLastOfService: Bool, realtime: Bool, legs: [Leg]) {
        self.departure = departure
        self.arrival = arrival
        self.isLastOfService = isLastOfService
        self.realtime = realtime
        self.legs = legs
    }

    public var durationMinutes: Int { ServiceTime.wholeMinutes(from: departure, to: arrival) }
    public var transitLegs: [Leg] { legs.filter { $0.mode.isTransit } }
    /// Boarding time of the first vehicle: "Dernier M6" / "Last M6".
    public var lastBoarding: Leg? { transitLegs.first }
    public var transferCount: Int { max(0, transitLegs.count - 1) }
    /// Walk legs plus the walking part of transfers.
    public var walkingMinutes: Int {
        legs.reduce(0) { sum, leg in
            switch leg.mode {
            case .walk: return sum + leg.durationMinutes
            case .transfer: return sum + (leg.walkMinutes ?? 0)
            default: return sum
            }
        }
    }
}

public struct NextDepartures: Codable, Equatable, Sendable {
    public var line: String
    public var mode: LegMode
    public var stop: String
    public var direction: String
    public var walkMinutes: Int
    /// Stops drawn on the simulated track (Mock only).
    public var track: [String]?
    public var trackStopIndex: Int?
    public var times: [Date]

    public init(line: String, mode: LegMode, stop: String, direction: String, walkMinutes: Int,
                track: [String]? = nil, trackStopIndex: Int? = nil, times: [Date]) {
        self.line = line
        self.mode = mode
        self.stop = stop
        self.direction = direction
        self.walkMinutes = walkMinutes
        self.track = track
        self.trackStopIndex = trackStopIndex
        self.times = times
    }
}

/// Expected results stored in fixtures (tests only).
public struct Checkpoint: Codable, Equatable, Sendable {
    public struct Next: Codable, Equatable, Sendable {
        public var inMinutes: Int
        public var `catch`: CatchStatus
    }
    public var label: String?
    public var now: Date?
    /// Absent = fresh data (fetchedAt == now).
    public var fetchedAt: Date?
    public var mochi: MochiState
    public var remainingMinutes: Int?
    public var recommendedDeparture: String?
    public var recommendedNextDay: Bool
    public var stale: Bool?
    public var next: Next?
}

/// One snapshot returned by a `TransitDataProvider` (shared contract v1, `shared/api-contracts/journey.schema.json`).
public struct TransitScenario: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var id: String
    public var description: String?
    public var source: DataSource
    public var timeZone: String
    public var fetchedAt: Date?
    public var now: Date?
    public var condition: DataCondition
    public var origin: Place
    public var journey: Journey?
    public var nextDepartures: NextDepartures?
    public var checkpoints: [Checkpoint]?

    public init(schemaVersion: Int = 1, id: String, description: String? = nil, source: DataSource,
                timeZone: String = ServiceTime.zoneIdentifier, fetchedAt: Date?, now: Date?, condition: DataCondition,
                origin: Place = Place(kind: .origin), journey: Journey?, nextDepartures: NextDepartures?,
                checkpoints: [Checkpoint]? = nil) {
        self.schemaVersion = schemaVersion
        self.id = id
        self.description = description
        self.source = source
        self.timeZone = timeZone
        self.fetchedAt = fetchedAt
        self.now = now
        self.condition = condition
        self.origin = origin
        self.journey = journey
        self.nextDepartures = nextDepartures
        self.checkpoints = checkpoints
    }

    public static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            guard let date = ServiceTime.parseISO(s) else {
                throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid ISO 8601 date: \(s)")
            }
            return date
        }
        return d
    }
}
