import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case fr, en

    /// French unless the system prefers English.
    public static func systemDefault(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        for tag in preferred {
            if tag.hasPrefix("fr") { return .fr }
            if tag.hasPrefix("en") { return .en }
        }
        return .fr
    }
}

public struct UserSettings: Equatable, Codable, Sendable {
    public var homeAddress: String
    public var useLocation: Bool
    public var manualStation: String
    public var language: AppLanguage

    public init(homeAddress: String = "", useLocation: Bool = true, manualStation: String = "",
                language: AppLanguage = .fr) {
        self.homeAddress = homeAddress
        self.useLocation = useLocation
        self.manualStation = manualStation
        self.language = language
    }
}

/// Local settings in UserDefaults (~/Library/Preferences on this Mac only).
/// The home address never leaves the device and is never written to the repository.
public final class SettingsStore: @unchecked Sendable {
    enum Key {
        static let homeAddress = "settings.homeAddress"
        static let useLocation = "settings.useLocation"
        static let manualStation = "settings.manualStation"
        static let language = "settings.language"
    }

    private let defaults: UserDefaults
    private let defaultLanguage: AppLanguage

    public init(defaults: UserDefaults = .standard, defaultLanguage: AppLanguage = .systemDefault()) {
        self.defaults = defaults
        self.defaultLanguage = defaultLanguage
    }

    public func load() -> UserSettings {
        UserSettings(
            homeAddress: defaults.string(forKey: Key.homeAddress) ?? "",
            useLocation: defaults.object(forKey: Key.useLocation) as? Bool ?? true,
            manualStation: defaults.string(forKey: Key.manualStation) ?? "",
            language: defaults.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:)) ?? defaultLanguage
        )
    }

    public func save(_ s: UserSettings) {
        defaults.set(s.homeAddress.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Key.homeAddress)
        defaults.set(s.useLocation, forKey: Key.useLocation)
        defaults.set(s.manualStation.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Key.manualStation)
        defaults.set(s.language.rawValue, forKey: Key.language)
    }

    public func saveLanguage(_ lang: AppLanguage) {
        defaults.set(lang.rawValue, forKey: Key.language)
    }

    /// Removes every saved setting (used by UI tests via the `--reset` launch argument).
    public func reset() {
        for k in [Key.homeAddress, Key.useLocation, Key.manualStation, Key.language] { defaults.removeObject(forKey: k) }
    }
}
