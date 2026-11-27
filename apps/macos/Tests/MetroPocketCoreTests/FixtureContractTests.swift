import Foundation
import Testing
@testable import MetroPocketCore

@Suite("Shared data contract and fixtures (#11)")
struct FixtureContractTests {
    static let names = MockTransitDataProvider.fixtureNames

    @Test func tenFixturesExistInShared() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: Repo.url("shared/test-fixtures").path)
            .filter { $0.hasSuffix(".json") }.sorted()
        #expect(files == Self.names.map { $0 + ".json" }.sorted())
        #expect(files.count == 10)
    }

    @Test(arguments: names) func fixtureMatchesSchema(name: String) throws {
        let schema = try JSONSerialization.jsonObject(with: Data(contentsOf: Repo.url("shared/api-contracts/journey.schema.json"))) as! [String: Any]
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: Repo.url("shared/test-fixtures/\(name).json")))
        let errors = MiniSchema(root: schema).validate(json, schema)
        #expect(errors.isEmpty, "\(name): \(errors)")
    }

    @Test func schemaValidatorRejectsBrokenData() throws {
        // Negative control: the validator must actually catch errors.
        let schema = try JSONSerialization.jsonObject(with: Data(contentsOf: Repo.url("shared/api-contracts/journey.schema.json"))) as! [String: Any]
        var json = try JSONSerialization.jsonObject(with: Data(contentsOf: Repo.url("shared/test-fixtures/normal.json"))) as! [String: Any]
        json["source"] = "fake"
        json.removeValue(forKey: "condition")
        var j = json["journey"] as! [String: Any]
        j["departure"] = "00:12"
        json["journey"] = j
        let errors = MiniSchema(root: schema).validate(json, schema)
        #expect(errors.count >= 3, "\(errors)")
    }

    @Test(arguments: names) func fixtureDecodesAndIsDemo(name: String) throws {
        let s = try MockTransitDataProvider.loadFixture(name)
        #expect(s.id == name)
        #expect(s.source == .demo)
        #expect(s.timeZone == "Europe/Paris")
        #expect(!(s.checkpoints ?? []).isEmpty)
    }

    @Test(arguments: names) func bundledCopyIsIdenticalToShared(name: String) throws {
        let shared = try Data(contentsOf: Repo.url("shared/test-fixtures/\(name).json"))
        let bundled = try Data(contentsOf: #require(CoreResources.url(name, ext: "json", subdirectory: "fixtures")))
        #expect(shared == bundled, "Run scripts/sync-shared.sh")
    }

    @Test func bundledFixtureFolderHasNoStrayFiles() throws {
        let dir = try #require(CoreResources.url("normal", ext: "json", subdirectory: "fixtures")).deletingLastPathComponent()
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
        #expect(files == Self.names.map { $0 + ".json" }.sorted())
    }

    @Test func bundledTranslationsAndTokensAreIdenticalToShared() throws {
        #expect(try Data(contentsOf: Repo.url("shared/translations/strings.json"))
                == Data(contentsOf: #require(CoreResources.url("strings", ext: "json", subdirectory: "translations"))))
        #expect(try Data(contentsOf: Repo.url("shared/design-tokens/tokens.json"))
                == Data(contentsOf: #require(CoreResources.url("tokens", ext: "json", subdirectory: "tokens"))))
    }

    @Test func tokensRulesMatchSwiftRules() throws {
        let tokens = try JSONSerialization.jsonObject(with: Data(contentsOf: Repo.url("shared/design-tokens/tokens.json"))) as! [String: Any]
        let rules = tokens["rules"] as! [String: Int]
        #expect(rules["recommendedMarginMinutes"] == Rules.recommendedMarginMinutes)
        #expect(rules["catchMarginMinutes"] == Rules.catchMarginMinutes)
        #expect(rules["staleAfterMinutes"] == Rules.staleAfterMinutes)
        #expect(rules["mochiIdleAboveMinutes"] == Rules.idleAboveMinutes)
        #expect(rules["mochiRunBelowMinutes"] == Rules.runBelowMinutes)
        let frames = tokens["mochiFrameSeconds"] as! [String: Double]
        for s in MochiState.allCases { #expect(frames[s.rawValue] == s.framePeriod) }
    }

    @Test(arguments: ["normal", "after-midnight", "dst-spring", "dst-autumn", "stale-data"])
    func validJourneysHaveContiguousLegs(name: String) throws {
        let j = try #require(try MockTransitDataProvider.loadFixture(name).journey)
        #expect(Rules.validate(j) == nil)
        let sum = j.legs.reduce(0) { $0 + $1.durationMinutes }
        #expect(sum == j.durationMinutes)
    }

    @Test func fixturesContainNoPersonalData() throws {
        // Only kind/stop names; the "home" place is a town name, never a street address.
        for name in Self.names {
            let text = try String(contentsOf: Repo.url("shared/test-fixtures/\(name).json"), encoding: .utf8)
            #expect(!text.lowercased().contains("rue "), "\(name)")
            #expect(!text.contains("latitude"), "\(name)")
        }
    }
}
