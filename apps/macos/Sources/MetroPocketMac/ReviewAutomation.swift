import AppKit
import MetroPocketCore
import MetroPocketUI
import SwiftUI

/// Review helper: drives the REAL running app (same model calls as the buttons) and saves PNGs of its
/// own windows with `cacheDisplay` (no screen-recording permission needed). It does not move the mouse,
/// so it proves the code paths and the real window rendering, not physical clicks.
@MainActor
enum ReviewAutomation {
    private static var started = false

    static func startIfRequested(model: AppModel) {
        guard !started else { return }
        started = true
        let o = MetroPocketApp.options
        if o.compact { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { WindowActions.shared.showCompact(model) } }
        guard let dir = o.captureDir else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var log: [[String: Any]] = []

        var steps: [(String, () -> Void)] = [("start", {})]
        if o.saveCheck {
            steps.append(("saved", {
                model.go(.settings)
                model.draft.useLocation = false
                model.draft.manualStation = "Nation"
                model.setLanguage(.fr)
                model.saveSettings()   // same call as the Save button
            }))
        }
        if o.tour {
            let original = model.settings.language
            let other: AppLanguage = original == .fr ? .en : .fr
            steps += [
                ("route", { model.go(.route) }),
                ("settings", { model.go(.settings) }),
                ("settings-\(other.rawValue)", { model.setLanguage(other, persist: false) }),
                ("home-\(other.rawValue)", { model.go(.home) }),
                ("home-480", { resizeMain(width: 480, height: 820) }),
                ("home-800", { resizeMain(width: 800, height: 640) }),
                ("home-1280", { resizeMain(width: 1280, height: 800) }),
                ("compact", { WindowActions.shared.showCompact(model) }),
                ("expanded", { WindowActions.shared.expand(model) }),
                ("restore-\(original.rawValue)", { model.setLanguage(original, persist: false); resizeMain(width: 1100, height: 760) }),
            ]
        }

        func run(_ i: Int) {
            guard i < steps.count else {
                let data = try? JSONSerialization.data(withJSONObject: log, options: [.prettyPrinted, .sortedKeys])
                try? data?.write(to: dir.appendingPathComponent("tour-log.json"))
                NSApp.terminate(nil)
                return
            }
            steps[i].1()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                let name = String(format: "%02d-%@", i, steps[i].0)
                let shots = capture(to: dir, name: name)
                log.append(["step": name, "screen": model.screen.rawValue, "language": model.settings.language.rawValue,
                            "compact": model.isCompact, "mochi": model.status.mochi.rawValue,
                            "windows": shots])
                run(i + 1)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { run(0) }
    }

    static func resizeMain(width: CGFloat, height: CGFloat) {
        guard let w = NSApp.windows.first(where: { $0.isVisible && ($0.identifier?.rawValue.hasPrefix("main") ?? false) }) else { return }
        w.setContentSize(NSSize(width: width, height: height))
    }

    /// Renders each visible window's content view to PNG. Returns window id → content size.
    static func capture(to dir: URL, name: String) -> [[String: Any]] {
        var out: [[String: Any]] = []
        for w in NSApp.windows where w.isVisible {
            guard let v = w.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { continue }
            v.cacheDisplay(in: v.bounds, to: rep)
            let id = (w.identifier?.rawValue ?? "window").components(separatedBy: "-").first ?? "window"
            let file = "\(name)-\(id).png"
            try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent(file))
            out.append(["id": id, "file": file, "width": Int(v.bounds.width), "height": Int(v.bounds.height),
                        "pixelsWide": rep.pixelsWide])
        }
        return out
    }
}
