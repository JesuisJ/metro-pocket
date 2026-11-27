import Foundation

/// Time helpers. All displayed times are Europe/Paris wall-clock times, whatever the Mac's own time zone.
/// Durations are always computed from absolute instants, so DST changes never add or remove an hour.
public enum ServiceTime {
    public static let zoneIdentifier = "Europe/Paris"
    public static let zone = TimeZone(identifier: zoneIdentifier)!
    /// A transit "service day" runs until this local hour of the next calendar day.
    public static let serviceDayEndHour = 4

    public static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }

    /// Accepts ISO 8601 with an explicit offset, with or without fractional seconds.
    public static func parseISO(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s)
    }

    /// "HH:mm" in Europe/Paris.
    public static func hm(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// Whole minutes between two instants, rounded toward −∞ (so 30 s late counts as −1 min).
    public static func wholeMinutes(from start: Date, to end: Date) -> Int {
        Int((end.timeIntervalSince(start) / 60).rounded(.down))
    }

    /// `+1` rule: the shown time is on a later Paris calendar day than "now"
    /// (e.g. now 23:49, time 00:07). After midnight no tag is needed.
    public static func isNextDay(_ date: Date, relativeTo now: Date?) -> Bool {
        guard let now else { return false }
        let cal = calendar
        return cal.startOfDay(for: date) > cal.startOfDay(for: now)
    }

    /// Service day (Paris): times before 04:00 belong to the previous calendar day's service.
    public static func serviceDay(for date: Date) -> DateComponents {
        let cal = calendar
        var c = cal.dateComponents([.year, .month, .day, .hour], from: date)
        if (c.hour ?? 0) < serviceDayEndHour,
           let prev = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: date)) {
            c = cal.dateComponents([.year, .month, .day], from: prev)
        } else {
            c = cal.dateComponents([.year, .month, .day], from: date)
        }
        return c
    }

    /// UTC offset in hours at that instant in Paris (1 in winter, 2 in summer).
    public static func utcOffsetHours(at date: Date) -> Int {
        zone.secondsFromGMT(for: date) / 3600
    }
}
