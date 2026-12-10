// Local settings, FR/EN strings and the countdown texts. Port of the Kotlin `Settings.kt`.
// The home address never leaves the PC, is never logged and is never written to the repository.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace MetroPocket.Core;

public enum AppLanguage { FR, EN }

public static class AppLanguages
{
    public static readonly AppLanguage[] All = { AppLanguage.FR, AppLanguage.EN };

    public static string Code(this AppLanguage l) => l == AppLanguage.FR ? "fr" : "en";

    public static AppLanguage? Of(string? code) => code switch
    {
        "fr" => AppLanguage.FR,
        "en" => AppLanguage.EN,
        _ => null,
    };

    /// <summary>French unless the system prefers English (same rule as macOS / iOS / Android / Linux).</summary>
    public static AppLanguage SystemDefault(IEnumerable<string> preferred)
    {
        foreach (var tag in preferred)
        {
            if (tag.StartsWith("fr", StringComparison.Ordinal)) return AppLanguage.FR;
            if (tag.StartsWith("en", StringComparison.Ordinal)) return AppLanguage.EN;
        }
        return AppLanguage.FR;
    }
}

public sealed record UserSettings(string HomeAddress = "", bool UseLocation = true, string ManualStation = "", AppLanguage Language = AppLanguage.FR);

/// <summary>Storage behind <see cref="SettingsStore"/>: a JSON file in the app, a dictionary in unit tests.</summary>
public interface IKeyValueStore
{
    string? GetString(string key);
    bool? GetBoolean(string key);
    /// <summary>Writes all values at once and returns only when they are on disk.</summary>
    void Write(IReadOnlyDictionary<string, string> strings, IReadOnlyDictionary<string, bool> booleans);
    void Remove(IEnumerable<string> keys);
}

public sealed class SettingsStore
{
    public static class Key
    {
        public const string HomeAddress = "settings.homeAddress";
        public const string UseLocation = "settings.useLocation";
        public const string ManualStation = "settings.manualStation";
        public const string Language = "settings.language";
        public static readonly IReadOnlyList<string> All = new[] { HomeAddress, UseLocation, ManualStation, Language };
    }

    private readonly IKeyValueStore _kv;
    private readonly AppLanguage _defaultLanguage;

    public SettingsStore(IKeyValueStore kv, AppLanguage defaultLanguage)
    {
        _kv = kv;
        _defaultLanguage = defaultLanguage;
    }

    public UserSettings Load() => new(
        HomeAddress: _kv.GetString(Key.HomeAddress) ?? "",
        UseLocation: _kv.GetBoolean(Key.UseLocation) ?? true,
        ManualStation: _kv.GetString(Key.ManualStation) ?? "",
        Language: AppLanguages.Of(_kv.GetString(Key.Language)) ?? _defaultLanguage);

    public void Save(UserSettings s) => _kv.Write(
        new Dictionary<string, string>
        {
            [Key.HomeAddress] = s.HomeAddress.Trim(),
            [Key.ManualStation] = s.ManualStation.Trim(),
            [Key.Language] = s.Language.Code(),
        },
        new Dictionary<string, bool> { [Key.UseLocation] = s.UseLocation });

    public void SaveLanguage(AppLanguage lang) =>
        _kv.Write(new Dictionary<string, string> { [Key.Language] = lang.Code() }, new Dictionary<string, bool>());

    /// <summary>Removes every saved setting (UI tests, `--reset`).</summary>
    public void Reset() => _kv.Remove(Key.All);
}

/// <summary>
/// Settings file: %LOCALAPPDATA%\MetroPocket\settings.json on Windows (per-user folder, user-only ACL by inheritance).
/// Written to a temporary file in the same folder and then moved over the old one, so a crash never leaves half a file.
/// A missing, oversized or broken file reads as "nothing saved" (defaults), never as a crash.
/// </summary>
public sealed class JsonFileKeyValueStore : IKeyValueStore
{
    public string Path { get; }
    private Dictionary<string, object> _values;

    public JsonFileKeyValueStore(string path)
    {
        Path = path;
        _values = ReadFile(path);
    }

    public static string DefaultPath() =>
        System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "MetroPocket", "settings.json");

    private static Dictionary<string, object> ReadFile(string path)
    {
        try
        {
            if (!File.Exists(path)) return new Dictionary<string, object>();
            return Json.Parse(Json.ReadTextFile(path)) is Dictionary<string, object> o ? o : new Dictionary<string, object>();
        }
        catch (Exception e) when (e is IOException || e is JsonException || e is UnauthorizedAccessException)
        {
            return new Dictionary<string, object>();
        }
    }

    public string? GetString(string key) => _values.TryGetValue(key, out var v) ? v as string : null;
    public bool? GetBoolean(string key) => _values.TryGetValue(key, out var v) && v is bool b ? b : null;

    public void Write(IReadOnlyDictionary<string, string> strings, IReadOnlyDictionary<string, bool> booleans)
    {
        var next = new Dictionary<string, object>(_values);
        foreach (var kv in strings) next[kv.Key] = kv.Value;
        foreach (var kv in booleans) next[kv.Key] = kv.Value;
        Persist(next);
        _values = next;
    }

    public void Remove(IEnumerable<string> keys)
    {
        var next = new Dictionary<string, object>(_values);
        foreach (var k in keys) next.Remove(k);
        if (next.Count == 0)
        {
            if (File.Exists(Path)) File.Delete(Path);
        }
        else Persist(next);
        _values = next;
    }

    private void Persist(Dictionary<string, object> values)
    {
        var dir = System.IO.Path.GetDirectoryName(System.IO.Path.GetFullPath(Path))!;
        Directory.CreateDirectory(dir);
        var known = values.Where(kv => kv.Value is string || kv.Value is bool).OrderBy(kv => kv.Key, StringComparer.Ordinal);
        var text = Json.WriteFlatObject(known);
        var tmp = System.IO.Path.Combine(dir, $".settings-{Guid.NewGuid():N}.tmp");
        try
        {
            using (var fs = new FileStream(tmp, FileMode.CreateNew, FileAccess.Write, FileShare.None))
            {
                var bytes = new System.Text.UTF8Encoding(false).GetBytes(text);
                fs.Write(bytes, 0, bytes.Length);
                fs.Flush(flushToDisk: true);
            }
#if NET7_0_OR_GREATER
            if (!OperatingSystem.IsWindows())
                File.SetUnixFileMode(tmp, UnixFileMode.UserRead | UnixFileMode.UserWrite);
#endif
            File.Move(tmp, Path, overwrite: true);
        }
        finally
        {
            if (File.Exists(tmp)) File.Delete(tmp);
        }
    }
}

/// <summary>
/// FR/EN strings from shared/translations/strings.json (same file for all 5 platforms).
/// In-app language switch, independent of the system language.
/// </summary>
public sealed class L10n
{
    public AppLanguage Language { get; }
    private readonly IReadOnlyDictionary<string, string> _table;

    public L10n(AppLanguage language, IReadOnlyDictionary<string, string> table)
    {
        Language = language;
        _table = table;
    }

    /// <summary>Missing keys return the key itself (tests check that no key is missing).</summary>
    public string T(string key, IReadOnlyDictionary<string, string>? vars = null)
    {
        var s = _table.TryGetValue(key, out var v) ? v : key;
        if (vars != null) foreach (var kv in vars) s = s.Replace("{" + kv.Key + "}", kv.Value);
        return s;
    }

    public bool Has(string key) => _table.ContainsKey(key);

    public string Bubble(MochiState s) => T("b_" + s.Raw());

    public string CatchLabel(CatchStatus c) => c switch
    {
        CatchStatus.Catchable => T("catchOk"),
        CatchStatus.Tight => T("catchTight"),
        _ => T("catchNo"),
    };

    public string Transfers(int n) => n switch
    {
        0 => T("transfers0"),
        1 => T("transfers1"),
        _ => T("transfersN", new Dictionary<string, string> { ["n"] = n.ToString(System.Globalization.CultureInfo.InvariantCulture) }),
    };

    public string Reason(UnknownReason r) => T("r_" + r.Raw());

    public static IReadOnlyDictionary<AppLanguage, IReadOnlyDictionary<string, string>> Tables(string stringsJson)
    {
        if (Json.Parse(stringsJson) is not Dictionary<string, object> root) throw new JsonException("strings root is not an object");
        var result = new Dictionary<AppLanguage, IReadOnlyDictionary<string, string>>();
        foreach (var lang in AppLanguages.All)
        {
            var table = new Dictionary<string, string>(StringComparer.Ordinal);
            if (root.TryGetValue(lang.Code(), out var t) && t is Dictionary<string, object> o)
                foreach (var kv in o)
                    table[kv.Key] = kv.Value as string ?? throw new JsonException($"{lang.Code()}.{kv.Key} is not a string");
            result[lang] = table;
        }
        return result;
    }
}

/// <summary>Countdown block of the LCD (port of Swift / Kotlin `Countdown`).</summary>
public sealed record Countdown(string Big, string Unit, string Label)
{
    public static Countdown Of(HomeStatus st, L10n l)
    {
        if (st.Mochi == MochiState.UNKNOWN) return new Countdown("--", "", l.T("unknownLbl"));
        if (st.Mochi == MochiState.MISSED) return new Countdown("--", "", l.T("missedLbl"));
        if (st.RemainingMinutes is not { } r) return new Countdown("--", "", l.T("unknownLbl"));
        var inv = System.Globalization.CultureInfo.InvariantCulture;
        return r < 0 ? new Countdown("+" + (-r).ToString(inv), l.T("min"), l.T("lateBy")) : new Countdown(r.ToString(inv), l.T("min"), l.T("leaveIn"));
    }

    /// <summary>Detail note under the LCD (DEADLINE_PASSED / MISSED / UNKNOWN).</summary>
    public static string? Detail(HomeStatus st, L10n l) => st.Mochi switch
    {
        MochiState.DEADLINE_PASSED => st.RouteStart is { } t ? l.T("d_DEADLINE_PASSED", new Dictionary<string, string> { ["t"] = ServiceTime.Hm(t) }) : null,
        MochiState.MISSED => l.T("d_MISSED"),
        MochiState.UNKNOWN => st.Reason is { } r ? l.Reason(r) : l.T("d_UNKNOWN"),
        _ => null,
    };
}
