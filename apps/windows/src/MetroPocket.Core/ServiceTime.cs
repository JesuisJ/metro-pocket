// Time helpers (port of the Swift / Kotlin / C `ServiceTime`). All displayed times are Europe/Paris wall-clock
// times, whatever the PC time zone. Durations are computed from absolute instants, so DST never adds or removes an hour.
using System;
using System.Globalization;
using System.Text.RegularExpressions;

namespace MetroPocket.Core;

public static class ServiceTime
{
    public const string ZoneId = "Europe/Paris";
    /// <summary>Windows registry name of the same zone (used only if the IANA id cannot be resolved).</summary>
    public const string WindowsZoneId = "Romance Standard Time";

    /// <summary>A transit "service day" runs until this local hour of the next calendar day.</summary>
    public const int ServiceDayEndHour = 4;

    /// <summary>
    /// Europe/Paris. .NET resolves the IANA id on every OS (on Windows through ICU, to the registry zone
    /// "Romance Standard Time"). The id actually used is exposed for the test report.
    /// </summary>
    public static readonly TimeZoneInfo Zone;
    public static readonly string ResolvedBy;

    static ServiceTime()
    {
        Zone = ResolveZone(out var how);
        ResolvedBy = how;
    }

    private static TimeZoneInfo ResolveZone(out string how)
    {
        try
        {
            var z = TimeZoneInfo.FindSystemTimeZoneById(ZoneId);
            how = $"{ZoneId} -> {z.Id}";
            return z;
        }
        catch (TimeZoneNotFoundException)
        {
            var z = TimeZoneInfo.FindSystemTimeZoneById(WindowsZoneId);
            how = $"{WindowsZoneId} (IANA id not available)";
            return z;
        }
    }

    // Same acceptance as Swift's ISO 8601 internet date-time: seconds and an explicit offset are required.
    private static readonly Regex IsoShape =
        new(@"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,7})?(Z|[+-]\d{2}:\d{2})$", RegexOptions.CultureInvariant);

    /// <summary>ISO 8601 with an explicit offset, with or without fractional seconds. null if invalid.</summary>
    public static DateTimeOffset? ParseIso(string s)
    {
        if (s is null || !IsoShape.IsMatch(s)) return null;
        var styles = DateTimeStyles.AssumeUniversal;
        return DateTimeOffset.TryParseExact(s, new[] { "yyyy-MM-dd'T'HH:mm:ss.FFFFFFFK", "yyyy-MM-dd'T'HH:mm:ssK" },
            CultureInfo.InvariantCulture, styles, out var t)
            ? t.ToUniversalTime()
            : null;
    }

    public static DateTimeOffset ToParis(DateTimeOffset t) => TimeZoneInfo.ConvertTime(t, Zone);

    /// <summary>"HH:mm" in Europe/Paris.</summary>
    public static string Hm(DateTimeOffset t) => ToParis(t).ToString("HH:mm", CultureInfo.InvariantCulture);

    /// <summary>Whole minutes between two instants, rounded toward −∞ (30 s late counts as −1 min).</summary>
    public static int WholeMinutes(DateTimeOffset from, DateTimeOffset to)
    {
        var ms = to.ToUnixTimeMilliseconds() - from.ToUnixTimeMilliseconds();
        return (int)FloorDiv(ms, 60_000L);
    }

    public static long FloorDiv(long a, long b)
    {
        var q = a / b;
        if ((a % b != 0) && ((a < 0) != (b < 0))) q--;
        return q;
    }

    public static long FloorMod(long a, long b) => a - FloorDiv(a, b) * b;

    public static DateOnly LocalDate(DateTimeOffset t) => DateOnly.FromDateTime(ToParis(t).DateTime);

    /// <summary>`+1` rule: the time is on a later Paris calendar day than "now" (now 23:49, time 00:07).</summary>
    public static bool IsNextDay(DateTimeOffset t, DateTimeOffset? now) => now is { } n && LocalDate(t) > LocalDate(n);

    /// <summary>Service day (Paris): times before 04:00 belong to the previous calendar day's service.</summary>
    public static DateOnly ServiceDay(DateTimeOffset t)
    {
        var p = ToParis(t);
        var d = DateOnly.FromDateTime(p.DateTime);
        return p.Hour < ServiceDayEndHour ? d.AddDays(-1) : d;
    }

    /// <summary>UTC offset in hours at that instant in Paris (1 in winter, 2 in summer).</summary>
    public static int UtcOffsetHours(DateTimeOffset t) => (int)Zone.GetUtcOffset(t).TotalHours;
}
