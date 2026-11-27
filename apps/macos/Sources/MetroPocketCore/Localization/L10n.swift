import Foundation

/// FR/EN strings from `shared/translations/strings.json` (same file for all 5 platforms).
/// In-app language switch, independent of the system language.
public struct L10n: Sendable {
    public let language: AppLanguage
    private let table: [String: String]

    public static let tables: [AppLanguage: [String: String]] = {
        guard let url = CoreResources.url("strings", ext: "json", subdirectory: "translations"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        var out: [AppLanguage: [String: String]] = [:]
        for lang in AppLanguage.allCases {
            out[lang] = obj[lang.rawValue] as? [String: String] ?? [:]
        }
        return out
    }()

    public init(_ language: AppLanguage) {
        self.language = language
        self.table = Self.tables[language] ?? [:]
    }

    /// Missing keys return the key itself (tests check that no key is missing).
    public func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        var s = table[key] ?? key
        for (k, v) in vars { s = s.replacingOccurrences(of: "{\(k)}", with: v) }
        return s
    }

    public func has(_ key: String) -> Bool { table[key] != nil }

    // Common derived strings
    public func bubble(_ s: MochiState) -> String { t("b_" + s.rawValue) }
    public func catchLabel(_ c: CatchStatus) -> String {
        switch c {
        case .catchable: return t("catchOk")
        case .tight: return t("catchTight")
        case .tooLate: return t("catchNo")
        }
    }
    public func transfers(_ n: Int) -> String {
        n == 0 ? t("transfers0") : n == 1 ? t("transfers1") : t("transfersN", ["n": String(n)])
    }
    public func reason(_ r: UnknownReason) -> String { t("r_" + r.rawValue) }
}
