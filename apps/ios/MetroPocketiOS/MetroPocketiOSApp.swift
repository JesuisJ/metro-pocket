import MetroPocketCore
import MetroPocketUI
import SwiftUI

/// Métro Pocket for iPhone (Swift + SwiftUI, native). Logic and design system come from the shared
/// Swift package in apps/macos (MetroPocketCore, MetroPocketUI); this target only holds the iOS entry point.
///
/// Launch arguments (review and UI tests only):
///   --scenario READY|…|dst-autumn   DEMO scenario     --lang fr|en   session language (not saved)
///   --screen home|route|settings    first screen      --pause        freeze the DEMO clock
///   --reset                         delete saved settings before starting
@main
struct MetroPocketiOSApp: App {
    @StateObject private var model: AppModel

    init() {
        Fonts.register()
        let args = CommandLine.arguments
        func value(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        let store = SettingsStore()
        if args.contains("--reset") { store.reset() }
        let scenario = value("--scenario").flatMap(DemoScenario.named) ?? .default
        let m = AppModel(store: store, scenario: scenario, paused: args.contains("--pause"))
        if let lang = value("--lang").flatMap(AppLanguage.init(rawValue:)) { m.setLanguage(lang, persist: false) }
        if let screen = value("--screen").flatMap(AppScreen.init(rawValue:)) { m.screen = screen }
        m.startTicking()
        _model = StateObject(wrappedValue: m)
    }

    var body: some Scene {
        WindowGroup {
            IOSRootView(model: model)
        }
    }
}
