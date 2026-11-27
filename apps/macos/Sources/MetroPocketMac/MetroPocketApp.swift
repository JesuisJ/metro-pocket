import AppKit
import MetroPocketCore
import MetroPocketUI
import SwiftUI

/// Launch options for review and automated checks. Normal users never need them.
///   --scenario READY|IDLE|…|dst-autumn   DEMO scenario (default READY)
///   --lang fr|en                          language for this session only (not saved)
///   --screen home|route|settings          first screen
///   --compact                             start in Compact Mode
///   --pause                               freeze the DEMO clock at the scenario time
///   --capture DIR                         save PNGs of the real app windows, then quit
///   --tour                                with --capture: walk through screens, language, sizes and Compact
///   --save-check                          with --capture: save test settings via the Save action (relaunch check)
struct LaunchOptions {
    var scenario = DemoScenario.default
    var lang: AppLanguage?
    var screen: AppScreen?
    var compact = false
    var pause = false
    var captureDir: URL?
    var tour = false
    var saveCheck = false

    init(_ args: [String] = CommandLine.arguments) {
        var i = 1
        func next() -> String? { i += 1; return i < args.count ? args[i] : nil }
        while i < args.count {
            switch args[i] {
            case "--scenario": if let v = next(), let s = DemoScenario.named(v) { scenario = s }
            case "--lang": lang = next().flatMap(AppLanguage.init(rawValue:))
            case "--screen": screen = next().flatMap(AppScreen.init(rawValue:))
            case "--compact": compact = true
            case "--pause": pause = true
            case "--capture": captureDir = next().map { URL(fileURLWithPath: $0, isDirectory: true) }
            case "--tour": tour = true
            case "--save-check": saveCheck = true
            default: break
            }
            i += 1
        }
    }
}

@MainActor
final class WindowActions {
    static let shared = WindowActions()
    var open: OpenWindowAction?
    var dismiss: DismissWindowAction?

    func showCompact(_ model: AppModel) {
        model.isCompact = true
        open?(id: "compact")
        dismiss?(id: "main")
    }

    func expand(_ model: AppModel) {
        model.isCompact = false
        open?(id: "main")
        dismiss?(id: "compact")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct MetroPocketApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model: AppModel
    static let options = LaunchOptions()

    init() {
        Fonts.register()
        let o = Self.options
        let m = AppModel(scenario: o.scenario, paused: o.pause || o.captureDir != nil)
        if let lang = o.lang { m.setLanguage(lang, persist: false) }
        if let s = o.screen { m.screen = s }
        m.startTicking()
        _model = StateObject(wrappedValue: m)
    }

    var body: some Scene {
        Window("Métro Pocket", id: "main") {
            MainWindow(model: model)
        }
        .defaultSize(width: 1100, height: 760)
        .windowResizability(.contentMinSize)
        .commands { AppCommands(model: model) }

        Window("Métro Pocket — Compact", id: "compact") {
            CompactWindow(model: model)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.topTrailing)
    }
}

struct MainWindow: View {
    @ObservedObject var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        MainView(model: model) { WindowActions.shared.showCompact(model) }
            .frame(minWidth: 480, minHeight: 560)
            .navigationTitle(model.l.t("appName"))
            .onAppear {
                WindowActions.shared.open = openWindow
                WindowActions.shared.dismiss = dismissWindow
                model.isCompact = false
                ReviewAutomation.startIfRequested(model: model)
            }
    }
}

struct CompactWindow: View {
    @ObservedObject var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        CompactView(model: model) { WindowActions.shared.expand(model) }
            .navigationTitle(model.l.t("compact"))
            .onAppear {
                WindowActions.shared.open = openWindow
                WindowActions.shared.dismiss = dismissWindow
                model.isCompact = true
            }
    }
}

/// Menu bar + keyboard shortcuts (⌘1/⌘2/⌘3 screens, ⌘, settings, ⇧⌘M compact, ⌘L language).
struct AppCommands: Commands {
    @ObservedObject var model: AppModel

    var body: some Commands {
        let l = model.l
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .appSettings) {
            Button(l.t("sSettings") + "…") { WindowActions.shared.expandIfCompact(model); model.go(.settings) }
                .keyboardShortcut(",", modifiers: .command)
        }
        CommandGroup(before: .toolbar) {
            Button(l.t("sHome")) { WindowActions.shared.expandIfCompact(model); model.go(.home) }.keyboardShortcut("1")
            Button(l.t("sRoute")) { WindowActions.shared.expandIfCompact(model); model.go(.route) }.keyboardShortcut("2")
            Button(l.t("sSettings")) { WindowActions.shared.expandIfCompact(model); model.go(.settings) }.keyboardShortcut("3")
            Divider()
            Button(model.isCompact ? l.t("expand") : l.t("compact")) {
                if model.isCompact { WindowActions.shared.expand(model) } else { WindowActions.shared.showCompact(model) }
            }
            .keyboardShortcut("m", modifiers: [.command, .shift])
            Button(l.t("menuLanguage")) { model.toggleLanguage() }.keyboardShortcut("l")
            Divider()
        }
        CommandMenu(l.t("menuDemo")) {
            Picker(l.t("menuScenario"), selection: Binding(get: { model.scenario.id }, set: { id in
                if let s = DemoScenario.named(id) { model.load(s) }
            })) {
                ForEach(DemoScenario.mochiStates) { s in Text(l.t("sc_" + s.id)).tag(s.id) }
                Divider()
                ForEach(DemoScenario.situations) { s in Text(l.t("sc_" + s.id)).tag(s.id) }
            }
            .pickerStyle(.inline)
            Divider()
            Button(model.clock.isPaused ? l.t("menuResume") : l.t("menuPause")) { model.togglePause() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            Button(l.t("menuRestart")) { model.restartScenarioTime() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
        }
    }
}

extension WindowActions {
    func expandIfCompact(_ model: AppModel) { if model.isCompact { expand(model) } }
}
