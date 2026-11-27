import Foundation
@testable import MetroPocketCore

enum Repo {
    /// Repository root, found from this source file (apps/macos/Tests/<target>/file → 5 levels up).
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static func url(_ rel: String) -> URL { root.appendingPathComponent(rel) }
}

func paris(_ iso: String) -> Date { ServiceTime.parseISO(iso)! }

/// Minimal JSON Schema (2020-12 subset) validator: type, const, enum, required, properties, items,
/// minItems, pattern, minimum, oneOf, $ref to #/$defs, format date-time. Enough for our contract.
struct MiniSchema {
    let root: [String: Any]

    func validate(_ value: Any?, _ schema: [String: Any], path: String = "$") -> [String] {
        if let ref = schema["$ref"] as? String {
            let name = ref.replacingOccurrences(of: "#/$defs/", with: "")
            guard let defs = root["$defs"] as? [String: Any], let s = defs[name] as? [String: Any] else { return ["\(path): bad ref \(ref)"] }
            return validate(value, s, path: path)
        }
        var errs: [String] = []
        if let one = schema["oneOf"] as? [[String: Any]] {
            let ok = one.filter { validate(value, $0, path: path).isEmpty }.count
            if ok != 1 { errs.append("\(path): oneOf matched \(ok)") }
            return errs
        }
        if let c = schema["const"] {
            if "\(c)" != "\(value ?? "null")" { errs.append("\(path): const \(c) != \(value ?? "null")") }
        }
        if let e = schema["enum"] as? [String] {
            if !(value is String) || !e.contains(value as! String) { errs.append("\(path): \(value ?? "null") not in enum") }
        }
        if let t = schema["type"] {
            let types = (t as? [String]) ?? [t as! String]
            if !types.contains(where: { matches(value, $0) }) { errs.append("\(path): expected \(types)"); return errs }
        }
        if let s = value as? String {
            if schema["format"] as? String == "date-time", ServiceTime.parseISO(s) == nil { errs.append("\(path): bad date-time") }
            if let p = schema["pattern"] as? String, s.range(of: p, options: .regularExpression) == nil { errs.append("\(path): pattern") }
        }
        if let n = value as? NSNumber, let m = schema["minimum"] as? NSNumber, n.doubleValue < m.doubleValue { errs.append("\(path): minimum") }
        if let o = value as? [String: Any] {
            for r in schema["required"] as? [String] ?? [] where o.index(forKey: r) == nil { errs.append("\(path): missing \(r)") }
            let props = schema["properties"] as? [String: Any] ?? [:]
            for (k, v) in o {
                if let ps = props[k] as? [String: Any] { errs += validate(v is NSNull ? nil : v, ps, path: "\(path).\(k)") }
            }
        }
        if let a = value as? [Any] {
            if let mi = schema["minItems"] as? Int, a.count < mi { errs.append("\(path): minItems") }
            if let item = schema["items"] as? [String: Any] {
                for (i, v) in a.enumerated() { errs += validate(v is NSNull ? nil : v, item, path: "\(path)[\(i)]") }
            }
        }
        return errs
    }

    private func matches(_ v: Any?, _ type: String) -> Bool {
        switch type {
        case "null": return v == nil
        case "string": return v is String
        case "boolean": return (v as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() } ?? false
        case "integer": return (v as? NSNumber).map { CFGetTypeID($0) != CFBooleanGetTypeID() && floor($0.doubleValue) == $0.doubleValue } ?? false
        case "number": return v is NSNumber
        case "object": return v is [String: Any]
        case "array": return v is [Any]
        default: return false
        }
    }
}
