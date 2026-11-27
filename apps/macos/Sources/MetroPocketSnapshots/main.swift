import AppKit
import MetroPocketCore
import MetroPocketUI
import SwiftUI

// Offscreen review renderer: hosts the real SwiftUI views in an NSHostingView inside an offscreen,
// never-shown window and saves PNGs with cacheDisplay. This is NOT a screenshot of the running app.
// Usage: swift run MetroPocketSnapshots <outDir> [--full]

@MainActor
func render<V: View>(_ view: V, width: CGFloat, height: CGFloat?, to url: URL) throws -> CGSize {
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .light))
    var size = CGSize(width: width, height: height ?? 100)
    if height == nil {
        host.frame = CGRect(origin: .zero, size: CGSize(width: width, height: 10))
        size.height = ceil(host.fittingSize.height)
    }
    let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -10000, y: -10000), size: size),
                          styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = host
    host.frame = CGRect(origin: .zero, size: size)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw CocoaError(.fileWriteUnknown) }
    host.cacheDisplay(in: host.bounds, to: rep)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    return size
}

@MainActor
func model(_ scenario: DemoScenario, _ lang: AppLanguage, _ screen: AppScreen, useLocation: Bool = true) -> AppModel {
    let suite = "metro-pocket-snapshots"
    let d = UserDefaults(suiteName: suite)!
    d.removePersistentDomain(forName: suite)
    let m = AppModel(store: SettingsStore(defaults: d, defaultLanguage: lang), scenario: scenario, paused: true, environment: [:])
    m.screen = screen
    if !useLocation {
        m.draft.useLocation = false
        m.draft.manualStation = "Place d’Italie"
        m.saveSettings()
        m.toast = nil
    }
    return m
}

@MainActor
func main() throws {
    let args = CommandLine.arguments
    guard args.count > 1 else { print("usage: MetroPocketSnapshots <outDir> [--full]"); exit(2) }
    let out = URL(fileURLWithPath: args[1], isDirectory: true)
    let full = args.contains("--full")
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    precondition(Fonts.register(), "fonts not registered")
    _ = NSApplication.shared
    var count = 0

    func shot(_ name: String, _ m: AppModel, width: CGFloat, height: CGFloat? = nil, compact: Bool = false) throws {
        let url = out.appendingPathComponent(name + ".png")
        let size = compact
            ? try render(CompactView(model: m, animated: false), width: 280, height: nil, to: url)
            : try render(MainView(model: m, animated: false), width: width, height: height ?? 800, to: url)
        count += 1
        print("\(name).png \(Int(size.width))x\(Int(size.height))")
    }

    let ready = DemoScenario.default
    for lang in AppLanguage.allCases {
        let L = lang.rawValue
        try shot("home-1280-\(L)", model(ready, lang, .home), width: 1280)
        try shot("home-800-\(L)", model(ready, lang, .home), width: 800, height: 900)
        try shot("home-480-\(L)", model(ready, lang, .home), width: 480, height: 1200)
        try shot("route-1280-\(L)", model(ready, lang, .route), width: 1280, height: 1000)
        try shot("settings-800-\(L)", model(ready, lang, .settings), width: 800, height: 900)
        try shot("compact-\(L)", model(ready, lang, .home), width: 280, compact: true)
    }
    try shot("settings-800-fr-manual", model(ready, .fr, .settings, useLocation: false), width: 800, height: 1000)
    for s in DemoScenario.mochiStates {
        try shot("state-\(s.id)-1280-fr", model(s, .fr, .home), width: 1280)
        try shot("state-\(s.id)-compact-en", model(s, .en, .home), width: 280, compact: true)
    }
    try shot("route-480-fr-MISSED", model(DemoScenario.named("MISSED")!, .fr, .route), width: 480, height: 1300)
    if full {
        for s in DemoScenario.all {
            for lang in AppLanguage.allCases {
                for scr in AppScreen.allCases {
                    try shot("full/\(s.id)-\(scr.rawValue)-\(lang.rawValue)-800", model(s, lang, scr), width: 800, height: 1000)
                }
            }
        }
    }
    print("rendered \(count) images")
}

try FileManager.default.createDirectory(at: URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".").appendingPathComponent("full"), withIntermediateDirectories: true)
try MainActor.assumeIsolated { try main() }
