import Foundation

public struct Coordinate: Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public enum ProviderError: Error, Equatable, Sendable {
    /// PRIM is on hold: no key, no request is ever sent.
    case notConfigured
    case notSupported
    case scenarioNotFound(String)
    case decoding(String)
}

/// Same interface name on all 5 platforms (docs/ARCHITECTURE.md). The UI only talks to this protocol,
/// so the Mock can later be replaced by PRIM without rewriting screens.
public protocol TransitDataProvider: Sendable {
    var source: DataSource { get }
    func searchPlaces(query: String) async throws -> [Place]
    func nearbyStops(around coordinate: Coordinate) async throws -> [Place]
    /// The last possible route home, plus next departures at the first boarding stop.
    func homeScenario(from origin: Place, at date: Date?) async throws -> TransitScenario
}

/// Loads bundled resources both from the .app (Contents/Resources) and from `swift run` / `swift test`.
enum CoreResources {
    static let bundleName = "MetroPocket_MetroPocketCore.bundle"
    static let bundle: Bundle = {
        let candidates = [Bundle.main.resourceURL, Bundle.main.bundleURL]
            .compactMap { $0?.appendingPathComponent(bundleName) }
        for url in candidates {
            if let b = Bundle(url: url) { return b }
        }
        return Bundle.module
    }()

    static func url(_ name: String, ext: String, subdirectory: String) -> URL? {
        bundle.url(forResource: name, withExtension: ext, subdirectory: subdirectory)
    }
}
