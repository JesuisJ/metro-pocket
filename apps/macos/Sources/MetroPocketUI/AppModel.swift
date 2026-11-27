import Combine
import Foundation
import MetroPocketCore
import SwiftUI

public enum AppScreen: String, CaseIterable, Sendable {
    case home, route, settings

    public var titleKey: String {
        switch self {
        case .home: return "sHome"
        case .route: return "sRoute"
        case .settings: return "sSettings"
        }
    }
    public var icon: String { rawValue }
}

/// DEMO clock: starts at the scenario's own "now" and runs in real time (or stays paused).
/// Countdown, Mochi and badges are all computed from this single clock.
public struct DemoClock: Equatable, Sendable {
    public var base: Date?
    public var startedAt: Date
    public var pausedElapsed: TimeInterval?

    public init(base: Date?, startedAt: Date = Date(), paused: Bool = false) {
        self.base = base
        self.startedAt = startedAt
        self.pausedElapsed = paused ? 0 : nil
    }

    public func elapsed(at real: Date) -> TimeInterval { pausedElapsed ?? max(0, real.timeIntervalSince(startedAt)) }
    public func now(at real: Date) -> Date? { base?.addingTimeInterval(elapsed(at: real)) }
    public var isPaused: Bool { pausedElapsed != nil }

    public mutating func pause(at real: Date) { if pausedElapsed == nil { pausedElapsed = elapsed(at: real) } }
    public mutating func resume(at real: Date) {
        if let e = pausedElapsed { startedAt = real.addingTimeInterval(-e); pausedElapsed = nil }
    }
}

@MainActor
public final class AppModel: ObservableObject {
    @Published public var screen: AppScreen = .home
    /// Saved settings (what the app uses).
    @Published public private(set) var settings: UserSettings
    /// Settings form being edited (saved with the Save button; language applies at once).
    @Published public var draft: UserSettings
    @Published public var toast: String?
    @Published public private(set) var scenario: DemoScenario
    @Published public private(set) var snapshot: TransitScenario?
    @Published public private(set) var loadError: String?
    @Published public private(set) var clock: DemoClock
    /// Real time, refreshed every second while the app runs.
    @Published public var realNow: Date
    @Published public var isCompact = false

    public let store: SettingsStore
    private let environment: [String: String]
    private var timer: AnyCancellable?

    public init(store: SettingsStore = SettingsStore(), scenario: DemoScenario = .default, paused: Bool = false,
                environment: [String: String] = ProcessInfo.processInfo.environment, realNow: Date = Date()) {
        self.store = store
        self.environment = environment
        let s = store.load()
        self.settings = s
        self.draft = s
        self.scenario = scenario
        self.realNow = realNow
        self.clock = DemoClock(base: nil, startedAt: realNow, paused: paused)
        load(scenario, paused: paused)
    }

    // MARK: Data

    public func load(_ sc: DemoScenario, paused: Bool? = nil) {
        scenario = sc
        let keepPaused = paused ?? clock.isPaused
        let provider = ProviderFactory.make(environment: environment, scenario: sc)
        do {
            guard let mock = provider as? MockTransitDataProvider else { throw ProviderError.notConfigured }
            snapshot = try mock.loadSnapshot()
            loadError = nil
        } catch {
            // PRIM stub or a broken fixture: show UNKNOWN, never fall back silently.
            snapshot = nil
            loadError = "\(error)"
        }
        clock = DemoClock(base: snapshot?.now, startedAt: realNow, paused: keepPaused)
    }

    public var demoNow: Date? { clock.now(at: realNow) }

    public var status: HomeStatus {
        guard let snapshot else {
            return HomeStatusEngine.compute(TransitScenario(id: "error", source: .prim, fetchedAt: nil, now: nil, condition: .apiError,
                                                            journey: nil, nextDepartures: nil), now: nil)
        }
        // The Mock "refreshes" with the running clock, so its data age stays the one of the fixture.
        let fetched = snapshot.fetchedAt?.addingTimeInterval(clock.elapsed(at: realNow))
        return HomeStatusEngine.compute(snapshot, now: demoNow, fetchedAt: fetched)
    }

    /// DEMO badge is mandatory for Mock data; no setting can hide it.
    public var showsDemoBadge: Bool { snapshot?.source != .prim }

    public func startTicking() {
        timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect().sink { [weak self] d in self?.realNow = d }
    }

    public func togglePause() {
        if clock.isPaused { clock.resume(at: realNow) } else { clock.pause(at: realNow) }
    }

    public func restartScenarioTime() { load(scenario) }

    // MARK: Language & settings

    public var l: L10n { L10n(settings.language) }

    public func setLanguage(_ lang: AppLanguage, persist: Bool = true) {
        settings.language = lang
        draft.language = lang
        if persist { store.saveLanguage(lang) }
    }

    public func toggleLanguage() { setLanguage(settings.language == .fr ? .en : .fr) }

    public var hasUnsavedChanges: Bool {
        var a = draft, b = settings
        a.language = .fr; b.language = .fr
        return a != b
    }

    public func saveSettings() {
        draft.language = settings.language
        store.save(draft)
        settings = store.load()
        draft = settings
        toast = l.t("saved")
    }

    public func go(_ s: AppScreen) {
        screen = s
        toast = nil
    }

    /// Origin label: current location, or the manual station when location is off.
    public var originLabel: String {
        if !settings.useLocation, !settings.manualStation.isEmpty { return settings.manualStation }
        return l.t("here")
    }
}
