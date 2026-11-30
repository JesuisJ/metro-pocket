import Foundation
import Testing
@testable import MetroPocketCore

@Suite("Providers")
struct ProviderTests {
    @Test func factoryUsesMockWithoutKeyOrWithDemoFlag() {
        #expect(ProviderFactory.choose(environment: [:]) == .mock)
        #expect(ProviderFactory.choose(environment: ["PRIM_API_KEY": "  "]) == .mock)
        #expect(ProviderFactory.choose(environment: ["PRIM_API_KEY": "x", "METRO_POCKET_DEMO": "1"]) == .mock)
        #expect(ProviderFactory.choose(environment: ["PRIM_API_KEY": "x"]) == .prim)
    }

    @Test func mockIsAlwaysDemo() async throws {
        for sc in DemoScenario.all {
            let p = MockTransitDataProvider(scenario: sc)
            #expect(p.source == .demo)
            #expect(try await p.homeScenario(from: Place(kind: .origin), at: nil).source == .demo)
        }
    }

    @Test func primStubNeverPretendsToWork() async {
        let p = PrimTransitDataProvider()
        await #expect(throws: ProviderError.notConfigured) { try await p.homeScenario(from: Place(kind: .origin), at: nil) }
        await #expect(throws: ProviderError.notConfigured) { try await p.searchPlaces(query: "Nation") }
    }

    @Test func mockSearchAndLocationAreNotFaked() async {
        let p = MockTransitDataProvider()
        await #expect(throws: ProviderError.notSupported) { try await p.searchPlaces(query: "Vincennes") }
        await #expect(throws: ProviderError.notSupported) { try await p.nearbyStops(around: Coordinate(latitude: 0, longitude: 0)) }
    }

    @Test func demoScenarioIdsAreUniqueAndResolvable() throws {
        #expect(Set(DemoScenario.all.map(\.id)).count == DemoScenario.all.count)
        #expect(DemoScenario.named("ready") == DemoScenario.default)
        #expect(DemoScenario.named("dst-autumn")?.fixture == "dst-autumn")
        #expect(DemoScenario.named("nope") == nil)
        for sc in DemoScenario.all { _ = try MockTransitDataProvider(scenario: sc).loadSnapshot() }
    }

    @Test func appSourcesDoNotUseTheNetwork() throws {
        // Static check: no networking API anywhere in the app sources (PRIM is on hold).
        let src = Repo.url("apps/macos/Sources")
        let e = FileManager.default.enumerator(at: src, includingPropertiesForKeys: nil)!
        var checked = 0
        for case let url as URL in e where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for banned in ["URLSession", "URLRequest", "NWConnection", "http://", "https://", "WKWebView", "WebKit"] {
                #expect(!text.contains(banned), "\(url.lastPathComponent) contains \(banned)")
            }
            checked += 1
        }
        #expect(checked > 10)
    }
}

@Suite("Settings persistence")
struct SettingsTests {
    func freshDefaults() -> UserDefaults {
        let name = "metro-pocket-tests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func defaultsWhenNothingSaved() {
        let s = SettingsStore(defaults: freshDefaults(), defaultLanguage: .fr).load()
        #expect(s == UserSettings(homeAddress: "", useLocation: true, manualStation: "", language: .fr))
    }

    @Test func saveThenNewInstanceRestores() {
        // A new store instance on the same domain = app relaunch.
        let d = freshDefaults()
        let saved = UserSettings(homeAddress: "  1 rue Test, 75000 Paris ", useLocation: false, manualStation: "Nation", language: .en)
        SettingsStore(defaults: d, defaultLanguage: .fr).save(saved)
        let restored = SettingsStore(defaults: d, defaultLanguage: .fr).load()
        #expect(restored.homeAddress == "1 rue Test, 75000 Paris")
        #expect(restored.useLocation == false && restored.manualStation == "Nation" && restored.language == .en)
    }

    @Test func languageCanBeSavedAlone() {
        let d = freshDefaults()
        SettingsStore(defaults: d, defaultLanguage: .fr).saveLanguage(.en)
        #expect(SettingsStore(defaults: d, defaultLanguage: .fr).load().language == .en)
    }

    @Test func resetRemovesEverySavedSetting() {
        let d = freshDefaults()
        let store = SettingsStore(defaults: d, defaultLanguage: .fr)
        store.save(UserSettings(homeAddress: "x", useLocation: false, manualStation: "y", language: .en))
        store.reset()
        #expect(store.load() == UserSettings(language: .fr))
    }

    @Test func systemLanguageDefault() {
        #expect(AppLanguage.systemDefault(preferred: ["en-GB"]) == .en)
        #expect(AppLanguage.systemDefault(preferred: ["ko-KR", "fr-FR"]) == .fr)
        #expect(AppLanguage.systemDefault(preferred: ["ko-KR"]) == .fr)
    }
}

@Suite("FR / EN strings")
struct L10nTests {
    @Test func sameKeysInBothLanguagesAndNoEmptyValue() {
        let fr = L10n.tables[.fr] ?? [:], en = L10n.tables[.en] ?? [:]
        #expect(fr.count > 100)
        #expect(Set(fr.keys) == Set(en.keys))
        for (k, v) in fr { #expect(!v.isEmpty, "fr.\(k)") }
        for (k, v) in en { #expect(!v.isEmpty, "en.\(k)") }
    }

    @Test func placeholdersMatchBetweenLanguages() throws {
        let fr = L10n.tables[.fr] ?? [:], en = L10n.tables[.en] ?? [:]
        let re = try NSRegularExpression(pattern: "\\{\\w+\\}")
        func ph(_ s: String) -> Set<String> {
            Set(re.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { String(s[Range($0.range, in: s)!]) })
        }
        for k in fr.keys { #expect(ph(fr[k]!) == ph(en[k] ?? ""), "\(k)") }
    }

    @Test func accentsArePreserved() {
        let fr = L10n(.fr)
        #expect(fr.t("sSettings") == "Réglages")
        #expect(fr.t("b_READY") == "Prépare-toi !")
        #expect(fr.t("lateBy").contains("Départ conseillé dépassé"))
        #expect(fr.t("appName") == "Métro Pocket")
    }

    @Test func everyStateAndBadgeIsTranslated() {
        for lang in AppLanguage.allCases {
            let l = L10n(lang)
            for s in MochiState.allCases { #expect(l.has("b_" + s.rawValue)) }
            for r in [UnknownReason.noData, .apiError, .noRoute, .locationDenied, .transferInvalid, .notLast] { #expect(l.has("r_" + r.rawValue)) }
            for sc in DemoScenario.all { #expect(l.has("sc_" + sc.id), "sc_\(sc.id)") }
        }
        #expect(L10n(.fr).catchLabel(.catchable) == "Attrapable" && L10n(.en).catchLabel(.tight) == "Tight")
        #expect(L10n(.fr).catchLabel(.tooLate) == "Trop tard")
    }

    @Test func marginTextsMatchTheRules() {
        #expect(L10n(.fr).t("margin").contains("\(Rules.recommendedMarginMinutes) min"))
        #expect(L10n(.en).t("margin").contains("\(Rules.recommendedMarginMinutes)-min"))
        #expect(L10n(.en).t("catchRule", ["m": "\(Rules.catchMarginMinutes)"]) == "Catchable = walk + 2-min margin.")
    }

    @Test func unavailableSearchIsExplained() {
        // The address search is not connected: the UI must say so and point to manual entry + save.
        #expect(L10n(.fr).t("searchUnavailable") == "Recherche indisponible")
        #expect(L10n(.en).t("searchUnavailable") == "Search unavailable")
        #expect(L10n(.fr).t("searchHow").contains("pas encore connectée"))
        #expect(L10n(.fr).t("searchHow").contains("puis enregistre"))
        #expect(L10n(.en).t("searchHow").contains("then save"))
    }

    @Test func pluralTransfers() {
        #expect(L10n(.fr).transfers(1) == "1 correspondance")
        #expect(L10n(.en).transfers(2) == "2 transfers")
        #expect(L10n(.en).transfers(0) == "Direct")
    }
}
