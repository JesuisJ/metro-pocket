import AppKit
import Foundation
import SwiftUI
import Testing
@testable import MetroPocketCore
@testable import MetroPocketUI

private let testsDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()

@Suite("Mochi v2 port")
struct MochiSpriteTests {
    /// Golden cells exported from design/assets/mochi-v2.js (the approved prototype) with Node.
    @Test func swiftPortMatchesThePrototypeCellByCell() throws {
        let data = try Data(contentsOf: testsDir.appendingPathComponent("Golden/mochi-v2-cells.json"))
        let golden = try JSONDecoder().decode([String: [[String]]].self, from: data)
        #expect(golden.count == 6)
        for s in MochiState.allCases {
            let frames = MochiSprite.frames(s)
            #expect(frames.count == 2)
            for (i, f) in frames.enumerated() {
                let mine = Set(f.map { "\($0.x),\($0.y),\($0.ink.rawValue)" })
                let theirs = Set(golden[s.rawValue]![i])
                #expect(mine == theirs, "\(s.rawValue) frame \(i): +\(mine.subtracting(theirs).sorted()) −\(theirs.subtracting(mine).sorted())")
            }
        }
    }

    @Test func framesDifferAndStayInsideTheViewBox() {
        let vb = MochiSprite.viewBox
        var signatures = Set<String>()
        for s in MochiState.allCases {
            let f = MochiSprite.frames(s)
            #expect(Set(f[0]) != Set(f[1]), "\(s) has no animation")
            for c in f[0] + f[1] {
                #expect(c.x >= vb.minX && c.x < vb.minX + vb.width && c.y >= vb.minY && c.y < vb.minY + vb.height)
            }
            signatures.insert(f[0].map { "\($0.x),\($0.y),\($0.ink.rawValue)" }.sorted().joined())
        }
        #expect(signatures.count == 6) // every state looks different (not colour only)
    }

    @Test func framePeriodsMatchTheSpec() {
        #expect(MochiState.allCases.map(\.framePeriod) == [1.6, 0.9, 0.36, 0.8, 1.3, 0.9])
    }
}

@Suite("Fonts (bundled, offline)")
struct FontTests {
    @Test func bundledFontsAndLicencesArePresentAndRegister() throws {
        for f in Fonts.fontFiles + Fonts.licenseFiles { #expect(Fonts.fileURL(f) != nil, "\(f)") }
        #expect(Fonts.register())
        #expect(Fonts.familyName(Fonts.pixelCTFont(16)) == "Pixelify Sans")
        #expect(Fonts.familyName(Fonts.digitCTFont(16)) == "Press Start 2P")
        let ofl = try String(contentsOf: try #require(Fonts.fileURL("OFL-PixelifySans.txt")), encoding: .utf8)
        #expect(ofl.contains("SIL OPEN FONT LICENSE"))
    }

    @Test func fontFolderHasExactlyTheExpectedFiles() throws {
        // Guards against stray copies such as "PixelifySans-wght 2.ttf" (seen once from Desktop sync).
        let dir = try #require(Fonts.fileURL("PixelifySans-wght.ttf")).deletingLastPathComponent()
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
        #expect(files == (Fonts.fontFiles + Fonts.licenseFiles).sorted())
    }

    @Test func everyPixelFontStringHasAllGlyphs() {
        let pixel = Fonts.pixelCTFont(16)
        for lang in AppLanguage.allCases {
            let l = L10n(lang)
            var texts = MochiState.allCases.map(l.bubble) + [l.t("lastRide"), l.t("nextTitle"), l.t("setTitle"), "Métro Pocket"]
            texts.append("\(l.t("lastRide")) · 34 \(l.t("min"))")
            for t in texts { #expect(Fonts.covers(pixel, t), "\(lang): \(t)") }
        }
        let digit = Fonts.digitCTFont(40)
        #expect(Fonts.covers(digit, "0123456789+-:"))
        // Arrows are never drawn with the pixel font (missing glyph).
        #expect(!Fonts.covers(pixel, "→"))
    }

    @Test(arguments: ["Vérifie ton trajet.", "Données fictives", "fi fl ff", "J’attends les infos…"])
    func noLigatureMergesLetters(text: String) {
        // Regression: "fi" became one glyph that reads like "A" / "F".
        #expect(Fonts.glyphCount(Fonts.pixelCTFont(16), text) == text.count)
    }

    @Test func pixelFontIsReallyThePixelFont() {
        #expect(Fonts.familyName(Fonts.pixelCTFont(17)) == "Pixelify Sans")
        #expect(Fonts.familyName(Fonts.digitCTFont(60)) == "Press Start 2P")
    }
}

@Suite("Layout and model")
@MainActor
struct ModelTests {
    func defaults() -> UserDefaults {
        let name = "metro-pocket-ui-tests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func makeModel(_ d: UserDefaults, scenario: DemoScenario = .default, paused: Bool = true, real: Date = Date()) -> AppModel {
        AppModel(store: SettingsStore(defaults: d, defaultLanguage: .fr), scenario: scenario, paused: paused, environment: [:], realNow: real)
    }

    @Test func breakpoints() {
        #expect(LayoutClass(width: 480) == .narrow)
        #expect(LayoutClass(width: 719) == .narrow)
        #expect(LayoutClass(width: 720) == .regular)
        #expect(LayoutClass(width: 1099) == .regular)
        #expect(LayoutClass(width: 1100) == .wide)
    }

    @Test func screensSwitch() {
        let m = makeModel(defaults())
        #expect(m.screen == .home)
        for s in [AppScreen.route, .settings, .home] { m.go(s); #expect(m.screen == s) }
    }

    @Test func languageSwitchChangesTextsAndPersists() {
        let d = defaults()
        let m = makeModel(d)
        #expect(m.l.t("sSettings") == "Réglages")
        m.toggleLanguage()
        #expect(m.l.t("sSettings") == "Settings" && m.l.bubble(.ready) == "Get ready!")
        #expect(makeModel(d).settings.language == .en) // relaunch
        m.setLanguage(.fr, persist: false)
        #expect(makeModel(d).settings.language == .en) // session-only override not saved
    }

    @Test func settingsSaveAndRestoreAfterRelaunch() {
        let d = defaults()
        let m = makeModel(d)
        m.draft.homeAddress = "1 rue Test, 75000 Paris"
        m.draft.useLocation = false
        m.draft.manualStation = "Nation"
        #expect(m.hasUnsavedChanges)
        m.saveSettings()
        #expect(!m.hasUnsavedChanges && m.toast == "Enregistré sur cet appareil.")
        let again = makeModel(d)
        #expect(again.settings.homeAddress == "1 rue Test, 75000 Paris")
        #expect(again.settings.useLocation == false && again.originLabel == "Nation")
    }

    @Test func unsavedEditsAreNotApplied() {
        let d = defaults()
        let m = makeModel(d)
        m.draft.useLocation = false
        m.draft.manualStation = "Bastille"
        #expect(m.originLabel == "Position actuelle")
        #expect(makeModel(d).settings.useLocation)
    }

    @Test func allScenariosLoadAndAlwaysShowDemo() {
        let m = makeModel(defaults())
        for sc in DemoScenario.all {
            m.load(sc)
            #expect(m.snapshot != nil && m.loadError == nil, "\(sc.id)")
            #expect(m.showsDemoBadge && m.status.source == .demo)
        }
    }

    @Test func runningClockMovesStatusFromReadyToRun() {
        let t0 = Date()
        let m = makeModel(defaults(), paused: false, real: t0)
        #expect(m.status.mochi == .ready && m.status.remainingMinutes == 18)
        m.realNow = t0.addingTimeInterval(9 * 60)  // 23:58
        #expect(m.status.mochi == .run && m.status.remainingMinutes == 9)
        m.togglePause()
        m.realNow = t0.addingTimeInterval(60 * 60)
        #expect(m.status.remainingMinutes == 9) // paused
        m.restartScenarioTime()
        #expect(m.demoNow.map(ServiceTime.hm) == "23:49")
    }

    @Test func runningClockKeepsMockDataFresh() {
        let t0 = Date()
        let m = makeModel(defaults(), paused: false, real: t0)
        m.realNow = t0.addingTimeInterval(30 * 60)
        #expect(!m.status.isStale)
        m.load(DemoScenario.named("stale-data")!)
        #expect(m.status.isStale && m.status.dataAgeMinutes == 20)
    }

    @Test func primProviderIsNeverReplacedSilently() {
        let m = AppModel(store: SettingsStore(defaults: defaults(), defaultLanguage: .fr), paused: true,
                         environment: ["PRIM_API_KEY": "placeholder"])
        #expect(m.snapshot == nil && m.loadError != nil)
        #expect(m.status.mochi == .unknown && !m.status.showsCountdown)
        #expect(!m.showsDemoBadge || m.status.source != .demo)
    }

    @Test func countdownTexts() {
        let fr = L10n(.fr)
        func cd(_ id: String) -> Countdown {
            let m = makeModel(defaults(), scenario: DemoScenario.named(id)!)
            return Countdown(m.status, fr)
        }
        #expect(cd("READY").big == "18" && cd("READY").label == "Départ dans")
        #expect(cd("DEADLINE_PASSED").big == "+2" && cd("DEADLINE_PASSED").label == "Départ conseillé dépassé de")
        #expect(cd("MISSED").big == "--" && cd("MISSED").unit.isEmpty)
        #expect(cd("UNKNOWN").big == "--" && cd("UNKNOWN").label == "Horaires indisponibles")
    }

    @Test func routeTimelineRows() throws {
        let j = try #require(try MockTransitDataProvider.loadFixture("normal").journey)
        let rows = TimelineRow.build(j, l: L10n(.fr), origin: "Position actuelle")
        #expect(rows.map(\.kind) == [.node, .walk, .node, .ride, .node, .transfer, .node, .ride, .node, .walk, .end])
        #expect(rows.compactMap { $0.time.map(ServiceTime.hm) } == ["00:12", "00:15", "00:30", "00:37", "00:40", "00:46"])
        #expect(rows[5].subtitle == "Marche 4 min + attente 3 min")
        #expect(rows[10].subtitle == "Maison · Vincennes")
        #expect(rows[7].subtitle == "1 arrêt · 3 min")
    }
}

@Suite("Offscreen rendering (NSHostingView, not a screenshot of the running app)")
@MainActor
struct RenderTests {
    func render<V: View>(_ v: V, _ w: CGFloat, _ h: CGFloat) -> NSBitmapImageRep? {
        let host = NSHostingView(rootView: v)
        let win = NSWindow(contentRect: CGRect(x: -9000, y: -9000, width: w, height: h), styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = host
        host.frame = CGRect(x: 0, y: 0, width: w, height: h)
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep
    }

    /// Counts pixels of a given colour in a sparse grid. The cached bitmap is tagged "calibrated RGB" but
    /// already holds near-sRGB values, so raw components are compared (tolerance ~6/255).
    func count(_ rep: NSBitmapImageRep, _ hex: UInt32) -> Int {
        let r = CGFloat((hex >> 16) & 0xFF) / 255, g = CGFloat((hex >> 8) & 0xFF) / 255, b = CGFloat(hex & 0xFF) / 255
        var n = 0
        for x in stride(from: 0, to: rep.pixelsWide, by: 3) {
            for y in stride(from: 0, to: rep.pixelsHigh, by: 3) {
                guard let c = rep.colorAt(x: x, y: y) else { continue }
                if abs(c.redComponent - r) < 0.035 && abs(c.greenComponent - g) < 0.035 && abs(c.blueComponent - b) < 0.035 { n += 1 }
            }
        }
        return n
    }

    func model(_ id: String, _ lang: AppLanguage, _ screen: AppScreen) -> AppModel {
        let name = "metro-pocket-render-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        let m = AppModel(store: SettingsStore(defaults: d, defaultLanguage: lang), scenario: DemoScenario.named(id)!, paused: true, environment: [:])
        m.screen = screen
        return m
    }

    @Test(arguments: [CGFloat(480), 800, 1280])
    func everyScreenStateAndLanguageRenders(width: CGFloat) throws {
        Fonts.register()
        for sc in DemoScenario.mochiStates {
            for lang in AppLanguage.allCases {
                for scr in AppScreen.allCases {
                    let rep = try #require(render(MainView(model: model(sc.id, lang, scr), animated: false), width, 800))
                    #expect(rep.pixelsWide >= Int(width))
                    // Shell background and dark ink are both present: the screen is not blank.
                    #expect(count(rep, 0xE5E3D7) > 100, "\(sc.id) \(scr) \(lang) \(width)")
                    #expect(count(rep, 0x293C27) > 20, "\(sc.id) \(scr) \(lang) \(width)")
                    if scr == .home {
                        #expect(count(rep, 0xB8C79B) > 200, "LCD green missing: \(sc.id) \(lang) \(width)")
                    }
                }
            }
        }
    }

    @Test func compactRendersAt280() throws {
        for sc in DemoScenario.mochiStates {
            let host = NSHostingView(rootView: CompactView(model: model(sc.id, .fr, .home), animated: false))
            #expect(host.fittingSize.width == 280, "\(sc.id)")
            let rep = try #require(render(CompactView(model: model(sc.id, .en, .home), animated: false), 280, host.fittingSize.height))
            #expect(count(rep, 0xB8C79B) > 200)
        }
    }

    @Test func mochiPixelsAreCrispNotBlurred() throws {
        // At 2× the Mochi outline must contain only palette colours: no blurred in-between greys.
        let rep = try #require(render(MochiView(state: .ready, label: "", animated: false).frame(width: 192, height: 138).background(Palette.lcd), 192, 138))
        let palette: [UInt32] = [0xB8C79B, 0x293C27, 0x879E72, 0xCBD8AF]
        var off = 0, total = 0
        for x in stride(from: 0, to: rep.pixelsWide, by: 1) {
            for y in stride(from: 0, to: rep.pixelsHigh, by: 2) {
                guard let c = rep.colorAt(x: x, y: y) else { continue }
                total += 1
                let ok = palette.contains { h in
                    abs(c.redComponent - CGFloat((h >> 16) & 0xFF) / 255) < 0.035 && abs(c.greenComponent - CGFloat((h >> 8) & 0xFF) / 255) < 0.035
                        && abs(c.blueComponent - CGFloat(h & 0xFF) / 255) < 0.035
                }
                if !ok { off += 1 }
            }
        }
        #expect(total > 1000)
        #expect(Double(off) / Double(total) < 0.01, "\(off)/\(total) blurred pixels")
    }
}
