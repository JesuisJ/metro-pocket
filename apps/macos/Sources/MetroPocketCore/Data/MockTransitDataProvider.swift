import Foundation

/// DEMO scenarios shown in the app's "Démo" menu. The six Mochi states come from the `normal` fixture
/// (different "now"), except UNKNOWN which uses the `unknown` fixture.
public struct DemoScenario: Hashable, Identifiable, Sendable {
    public var id: String            // menu / launch-argument id, e.g. "READY" or "dst-autumn"
    public var fixture: String       // file name in shared/test-fixtures
    public var checkpointLabel: String?

    public static let mochiStates: [DemoScenario] = MochiState.allCases.map { s in
        s == .unknown ? DemoScenario(id: s.rawValue, fixture: "unknown", checkpointLabel: "UNKNOWN")
                      : DemoScenario(id: s.rawValue, fixture: "normal", checkpointLabel: s.rawValue)
    }
    public static let situations: [DemoScenario] = [
        "after-midnight", "dst-spring", "dst-autumn", "transfer-fail", "no-route",
        "permission-denied", "api-error", "stale-data",
    ].map { DemoScenario(id: $0, fixture: $0, checkpointLabel: nil) }
    public static let all = mochiStates + situations
    public static let `default` = mochiStates[1] // READY 23:49, same as the approved prototype

    public static func named(_ id: String) -> DemoScenario? {
        all.first { $0.id.caseInsensitiveCompare(id) == .orderedSame }
    }
}

/// Reads `shared/test-fixtures` JSON bundled in the app. Never touches the network. Always `source == .demo`.
public struct MockTransitDataProvider: TransitDataProvider {
    public let source: DataSource = .demo
    public let scenario: DemoScenario

    public init(scenario: DemoScenario = .default) {
        self.scenario = scenario
    }

    public static let fixtureNames = [
        "normal", "after-midnight", "dst-spring", "dst-autumn", "transfer-fail",
        "no-route", "permission-denied", "api-error", "stale-data", "unknown",
    ]

    public static func loadFixture(_ name: String) throws -> TransitScenario {
        guard let url = CoreResources.url(name, ext: "json", subdirectory: "fixtures") else {
            throw ProviderError.scenarioNotFound(name)
        }
        do {
            var s = try TransitScenario.decoder().decode(TransitScenario.self, from: Data(contentsOf: url))
            // Mock data is DEMO by definition, whatever the file says.
            s.source = .demo
            return s
        } catch {
            throw ProviderError.decoding("\(name): \(error)")
        }
    }

    /// The scenario snapshot with its reference "now" (checkpoint time for the Mochi review states).
    public func loadSnapshot() throws -> TransitScenario {
        var s = try Self.loadFixture(scenario.fixture)
        if let label = scenario.checkpointLabel, let cp = s.checkpoints?.first(where: { $0.label == label }) {
            s.now = cp.now
            if s.fetchedAt != nil, s.id == "normal" { s.fetchedAt = cp.now }
        }
        return s
    }

    public func searchPlaces(query: String) async throws -> [Place] {
        throw ProviderError.notSupported // address search is not connected (DEMO)
    }

    public func nearbyStops(around coordinate: Coordinate) async throws -> [Place] {
        throw ProviderError.notSupported // location is not connected (DEMO)
    }

    public func homeScenario(from origin: Place, at date: Date?) async throws -> TransitScenario {
        try loadSnapshot()
    }
}

/// PRIM is on hold (Issues #21–#22). This stub never sends a request and always reports `.notConfigured`.
public struct PrimTransitDataProvider: TransitDataProvider {
    public let source: DataSource = .prim
    public init() {}
    public func searchPlaces(query: String) async throws -> [Place] { throw ProviderError.notConfigured }
    public func nearbyStops(around coordinate: Coordinate) async throws -> [Place] { throw ProviderError.notConfigured }
    public func homeScenario(from origin: Place, at date: Date?) async throws -> TransitScenario {
        throw ProviderError.notConfigured
    }
}

public enum ProviderFactory {
    public enum Choice: Equatable, Sendable { case mock, prim }

    /// No key or METRO_POCKET_DEMO=1 → Mock. A PRIM failure is never silently replaced by Mock
    /// (the factory chooses once; errors are shown as UNKNOWN by the caller).
    public static func choose(environment: [String: String]) -> Choice {
        let key = environment["PRIM_API_KEY"]?.trimmingCharacters(in: .whitespaces) ?? ""
        if environment["METRO_POCKET_DEMO"] == "1" || key.isEmpty { return .mock }
        return .prim
    }

    /// While PRIM is on hold the app always builds the Mock provider; `.prim` would return the stub.
    public static func make(environment: [String: String], scenario: DemoScenario = .default) -> any TransitDataProvider {
        switch choose(environment: environment) {
        case .mock: return MockTransitDataProvider(scenario: scenario)
        case .prim: return PrimTransitDataProvider()
        }
    }
}
