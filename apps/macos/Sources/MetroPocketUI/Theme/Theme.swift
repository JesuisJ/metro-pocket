import CoreText
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Concept D colour tokens (docs/DESIGN.md, shared/design-tokens/tokens.json).
public enum Palette {
    public static let shell = Color(hex: 0xE5E3D7)
    public static let shellDark = Color(hex: 0xC9C6B4)
    public static let shellInk = Color(hex: 0x5E5B4C)
    public static let lcd = Color(hex: 0xB8C79B)
    public static let lcdSecondary = Color(hex: 0x879E72)
    public static let lcdHighlight = Color(hex: 0xCBD8AF)
    public static let pixelSecondary = Color(hex: 0x526B43)
    public static let pixelPrimary = Color(hex: 0x293C27)
    public static let paper = Color(hex: 0xF4F2E8)
    public static let alert = Color(hex: 0x8A3B2E)
    /// Settings text field background (prototype: #FFF).
    public static let field = Color.white

    public static let hex: [String: UInt32] = [
        "shell": 0xE5E3D7, "shellDark": 0xC9C6B4, "shellInk": 0x5E5B4C, "lcd": 0xB8C79B, "lcdSecondary": 0x879E72,
        "lcdHighlight": 0xCBD8AF, "pixelSecondary": 0x526B43, "pixelPrimary": 0x293C27, "paper": 0xF4F2E8, "alert": 0x8A3B2E,
    ]
}

public extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

public enum Spacing {
    public static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, xl: CGFloat = 24
}

public enum Radius {
    public static let card: CGFloat = 16, device: CGFloat = 22, bezel: CGFloat = 14, lcd: CGFloat = 6, button: CGFloat = 12
}

/// Bundled OFL pixel fonts. Pixel fonts are only for the logo, countdown, bubbles and card titles (≥ 17 pt);
/// every small label uses the system font (DESIGN.md typography rule).
public enum Fonts {
    public static let pixelName = "PixelifySans-Regular"
    public static let digitName = "PressStart2P-Regular"
    private static let wghtAxis = NSNumber(value: 0x7767_6874) // 'wght'

    public static let fontFiles = ["PixelifySans-wght.ttf", "PressStart2P-Regular.ttf"]
    public static let licenseFiles = ["OFL-PixelifySans.txt", "OFL-PressStart2P.txt"]

    static let bundleName = "MetroPocket_MetroPocketUI.bundle"
    static let bundle: Bundle = {
        let candidates = [Bundle.main.resourceURL, Bundle.main.bundleURL].compactMap { $0?.appendingPathComponent(bundleName) }
        for url in candidates { if let b = Bundle(url: url) { return b } }
        return Bundle.module
    }()

    public static func fileURL(_ file: String) -> URL? {
        let parts = file.split(separator: ".")
        return bundle.url(forResource: String(parts[0]), withExtension: String(parts[1]), subdirectory: "Fonts")
    }

    private static var registered = false
    /// Registers the bundled fonts for this process only (no system install, works offline).
    @discardableResult
    public static func register() -> Bool {
        if registered { return true }
        var ok = true
        for f in fontFiles {
            guard let url = fileURL(f) else { ok = false; continue }
            var err: Unmanaged<CFError>?
            if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &err) {
                // Already registered is fine; anything else is a failure.
                let code = (err?.takeRetainedValue()).map { CFErrorGetCode($0) } ?? 0
                if code != CTFontManagerError.alreadyRegistered.rawValue { ok = false }
            }
        }
        registered = ok
        return ok && familyName(CTFontCreateWithName(pixelName as CFString, 12, nil)) == "Pixelify Sans"
            && familyName(CTFontCreateWithName(digitName as CFString, 12, nil)) == "Press Start 2P"
    }

    /// Ligatures off: Pixelify Sans turns "fi" into one glyph that reads like "A" ("fictives" → "Actives",
    /// "Vérifie" → "VériFie"). Same fix as `font-variant-ligatures: none` in the prototype.
    static let noLigatures: [[String: Any]] = [
        [kCTFontFeatureTypeIdentifierKey as String: kLigaturesType, kCTFontFeatureSelectorIdentifierKey as String: kCommonLigaturesOffSelector],
        [kCTFontFeatureTypeIdentifierKey as String: kLigaturesType, kCTFontFeatureSelectorIdentifierKey as String: kRareLigaturesOffSelector],
        [kCTFontOpenTypeFeatureTag as String: "liga", kCTFontOpenTypeFeatureValue as String: 0],
        [kCTFontOpenTypeFeatureTag as String: "dlig", kCTFontOpenTypeFeatureValue as String: 0],
    ]

    /// CoreText only, so the same code runs on macOS and iOS.
    static func make(_ name: String, _ size: CGFloat, weight: CGFloat?) -> CTFont {
        register()
        var attrs: [String: Any] = [kCTFontNameAttribute as String: name, kCTFontFeatureSettingsAttribute as String: noLigatures]
        if let weight { attrs[kCTFontVariationAttribute as String] = [wghtAxis: NSNumber(value: Double(weight))] }
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(attrs as CFDictionary), size, nil)
    }

    public static func pixelCTFont(_ size: CGFloat, weight: CGFloat = 600) -> CTFont { make(pixelName, size, weight: weight) }
    public static func digitCTFont(_ size: CGFloat) -> CTFont { make(digitName, size, weight: nil) }
    public static func familyName(_ font: CTFont) -> String { CTFontCopyFamilyName(font) as String }

    /// Number of glyphs CoreText draws for `text` (used to prove no ligature merges letters).
    public static func glyphCount(_ font: CTFont, _ text: String) -> Int {
        let str = CFAttributedStringCreate(nil, text as CFString, [kCTFontAttributeName: font] as CFDictionary)!
        return CTLineGetGlyphCount(CTLineCreateWithAttributedString(str))
    }

    /// Pixelify Sans (logo 20, bubble 16, card title 17).
    public static func pixel(_ size: CGFloat, weight: CGFloat = 600) -> Font { Font(pixelCTFont(size, weight: weight)) }
    /// Press Start 2P (countdown 40/60/36, top clock 11).
    public static func digit(_ size: CGFloat) -> Font { Font(digitCTFont(size)) }
    public static func body(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: scaled(size), weight: weight).monospacedDigit()
    }

    /// True when every character of `text` has a glyph in the font (no silent fallback).
    public static func covers(_ font: CTFont, _ text: String) -> Bool {
        let chars = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: chars.count)
        return CTFontGetGlyphsForCharacters(font, chars, &glyphs, chars.count)
    }
}

/// Window-width layouts (DESIGN.md responsive rules).
public enum LayoutClass: Equatable, Sendable {
    case narrow   // < 720: one column, bottom tabs
    case regular  // ≥ 720: LCD | cards, top tabs
    case wide     // ≥ 1100: cards in 2 columns + route strip

    public init(width: CGFloat) {
        if width >= 1100 { self = .wide } else if width >= 720 { self = .regular } else { self = .narrow }
    }
}

public extension Fonts {
    /// iOS: system text follows Dynamic Type (capped at 1.35× so the LCD layout keeps working).
    /// macOS: unchanged sizes. Pixel fonts keep their fixed design sizes.
    static func scaled(_ size: CGFloat) -> CGFloat {
        #if os(iOS)
        return min(UIFontMetrics.default.scaledValue(for: size), size * 1.35)
        #else
        return size
        #endif
    }
}

public extension Font {
    /// System font with Dynamic Type scaling on iOS (same size as before on macOS).
    static func sys(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: Fonts.scaled(size), weight: weight)
    }
}
