// Providers, settings (memory and file), FR/EN strings, Mochi sprite and route timeline. Same cases as the Kotlin tests,
// plus the Windows settings file (atomic write, broken file, reset) and a static "no network" check of apps/windows.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using MetroPocket.Core;

namespace MetroPocket.Core.Tests;

public static class ProviderTests
{
    [Test]
    public static void FactoryUsesMockWithoutKeyOrWithDemoFlag()
    {
        A.Eq(ProviderFactory.Choice.Mock, ProviderFactory.Choose(new Dictionary<string, string>()));
        A.Eq(ProviderFactory.Choice.Mock, ProviderFactory.Choose(new Dictionary<string, string> { ["PRIM_API_KEY"] = "  " }));
        A.Eq(ProviderFactory.Choice.Mock, ProviderFactory.Choose(new Dictionary<string, string> { ["PRIM_API_KEY"] = "x", ["METRO_POCKET_DEMO"] = "1" }));
        A.Eq(ProviderFactory.Choice.Prim, ProviderFactory.Choose(new Dictionary<string, string> { ["PRIM_API_KEY"] = "x" }));
    }

    [Test]
    public static void MockIsAlwaysDemo()
    {
        foreach (var sc in DemoScenario.All)
        {
            var p = new MockTransitDataProvider(Repo.Reader, sc);
            A.Eq(DataSource.Demo, p.Source);
            A.Eq(DataSource.Demo, p.HomeScenario(new Place(PlaceKind.Origin)).Source, sc.Id);
        }
    }

    [Test]
    public static void PrimStubNeverPretendsToWork()
    {
        var p = new PrimTransitDataProvider();
        A.Throws<ProviderError.NotConfigured>(() => p.HomeScenario(new Place(PlaceKind.Origin)));
        A.Throws<ProviderError.NotConfigured>(() => p.SearchPlaces("Nation"));
        A.Throws<ProviderError.NotConfigured>(() => p.NearbyStops(new Coordinate(0, 0)));
    }

    [Test]
    public static void MockSearchAndLocationAreNotFaked()
    {
        var p = new MockTransitDataProvider(Repo.Reader);
        A.Throws<ProviderError.NotSupported>(() => p.SearchPlaces("Vincennes"));
        A.Throws<ProviderError.NotSupported>(() => p.NearbyStops(new Coordinate(0, 0)));
    }

    [Test]
    public static void BrokenOrMissingFixtureIsAnErrorNotAFallback()
    {
        var missing = new MockTransitDataProvider(_ => throw new FileNotFoundException("no file"), DemoScenario.Default);
        A.Throws<ProviderError.ScenarioNotFound>(() => missing.LoadSnapshot());
        var broken = new MockTransitDataProvider(_ => "{\"id\":", DemoScenario.Default);
        A.Throws<ProviderError.Decoding>(() => broken.LoadSnapshot());
    }

    [Test]
    public static void DemoScenarioIdsAreUniqueAndResolvable()
    {
        A.Eq(DemoScenario.All.Count, DemoScenario.All.Select(s => s.Id).Distinct().Count());
        A.Eq(14, DemoScenario.All.Count);
        A.Eq(DemoScenario.Default, DemoScenario.Named("ready"));
        A.Eq("dst-autumn", DemoScenario.Named("dst-autumn")?.Fixture);
        A.Null(DemoScenario.Named("nope"));
        foreach (var sc in DemoScenario.All) new MockTransitDataProvider(Repo.Reader, sc).LoadSnapshot();
    }

    [Test]
    public static void DataDirectoryReaderRefusesPathsOutsideTheDataFolder()
    {
        var reader = DataDirectory.Reader(Repo.File("shared"));
        A.Throws<ArgumentException>(() => reader("../README.md"));
        A.Throws<ArgumentException>(() => reader("fixtures/../../README.md"));
        A.Throws<ArgumentException>(() => reader("secrets.json"));
        A.Throws<ArgumentException>(() => reader(Repo.File("shared/translations/strings.json")));
    }

    /// <summary>Static check: no networking, location or web-view API anywhere in the Windows sources.</summary>
    [Test]
    public static void WindowsSourcesDoNotUseTheNetwork()
    {
        var src = Repo.File("apps/windows/src");
        var banned = new[]
        {
            "HttpClient", "WebClient", "HttpWebRequest", "WebRequest", "System.Net.Sockets", "TcpClient", "UdpClient", "Socket(",
            "WebView", "Geolocator", "Geolocation", "http://", "https://", "Windows.Web.",
        };
        var files = Directory.EnumerateFiles(src, "*.*", SearchOption.AllDirectories)
            .Where(f => (f.EndsWith(".cs", StringComparison.Ordinal) || f.EndsWith(".xaml", StringComparison.Ordinal))
                        && !f.Contains($"{Path.DirectorySeparatorChar}obj{Path.DirectorySeparatorChar}")
                        && !f.Contains($"{Path.DirectorySeparatorChar}bin{Path.DirectorySeparatorChar}"))
            .ToList();
        foreach (var f in files)
        {
            // XAML namespace URIs are names, not network addresses.
            var text = Regex.Replace(File.ReadAllText(f), "xmlns(:\\w+)?=\"http://schemas\\.(microsoft|openxmlformats)\\.com/[^\"]*\"", "");
            foreach (var b in banned) A.False(text.Contains(b), $"{Path.GetFileName(f)} contains {b}");
        }
        A.True(files.Count >= 10, $"files checked: {files.Count}");
    }
}

public static class SettingsTests
{
    private sealed class MemoryKv : IKeyValueStore
    {
        public readonly Dictionary<string, string> Strings = new();
        public readonly Dictionary<string, bool> Bools = new();
        public string? GetString(string key) => Strings.TryGetValue(key, out var v) ? v : null;
        public bool? GetBoolean(string key) => Bools.TryGetValue(key, out var v) ? v : null;

        public void Write(IReadOnlyDictionary<string, string> strings, IReadOnlyDictionary<string, bool> booleans)
        {
            foreach (var kv in strings) Strings[kv.Key] = kv.Value;
            foreach (var kv in booleans) Bools[kv.Key] = kv.Value;
        }

        public void Remove(IEnumerable<string> keys)
        {
            foreach (var k in keys) { Strings.Remove(k); Bools.Remove(k); }
        }
    }

    // Fictional test address only.
    private const string Address = "8 rue de l'Exemple-Côté, 94300 Vincennes";

    [Test]
    public static void DefaultsWhenNothingSaved() =>
        A.Eq(new UserSettings("", true, "", AppLanguage.FR), new SettingsStore(new MemoryKv(), AppLanguage.FR).Load());

    [Test]
    public static void SaveThenNewInstanceRestores()
    {
        var kv = new MemoryKv();
        new SettingsStore(kv, AppLanguage.FR).Save(new UserSettings("  1 rue Test, 75000 Paris ", false, "Nation", AppLanguage.EN));
        var r = new SettingsStore(kv, AppLanguage.FR).Load();
        A.Eq("1 rue Test, 75000 Paris", r.HomeAddress);
        A.True(!r.UseLocation && r.ManualStation == "Nation" && r.Language == AppLanguage.EN);
    }

    [Test]
    public static void LanguageCanBeSavedAlone()
    {
        var kv = new MemoryKv();
        new SettingsStore(kv, AppLanguage.FR).SaveLanguage(AppLanguage.EN);
        A.Eq(AppLanguage.EN, new SettingsStore(kv, AppLanguage.FR).Load().Language);
    }

    [Test]
    public static void ResetRemovesEverySavedSetting()
    {
        var store = new SettingsStore(new MemoryKv(), AppLanguage.FR);
        store.Save(new UserSettings("x", false, "y", AppLanguage.EN));
        store.Reset();
        A.Eq(new UserSettings(Language: AppLanguage.FR), store.Load());
    }

    [Test]
    public static void SystemLanguageDefault()
    {
        A.Eq(AppLanguage.EN, AppLanguages.SystemDefault(new[] { "en-GB" }));
        A.Eq(AppLanguage.FR, AppLanguages.SystemDefault(new[] { "ko-KR", "fr-FR" }));
        A.Eq(AppLanguage.FR, AppLanguages.SystemDefault(new[] { "ko-KR" }));
    }

    private static string TempDir()
    {
        var d = Path.Combine(Path.GetTempPath(), "mp-settings-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(d);
        return d;
    }

    [Test]
    public static void FileStoreSurvivesRelaunchWithAccents()
    {
        var dir = TempDir();
        try
        {
            var path = Path.Combine(dir, "MetroPocket", "settings.json");
            new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.FR)
                .Save(new UserSettings($"  {Address} ", false, "Château de Vincennes", AppLanguage.EN));
            A.True(File.Exists(path), "file written");
            // New store instance on the same file = app relaunch.
            var r = new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.FR).Load();
            A.Eq(Address, r.HomeAddress);
            A.Eq("Château de Vincennes", r.ManualStation);
            A.True(!r.UseLocation && r.Language == AppLanguage.EN);
            A.Eq(0, Directory.GetFiles(Path.GetDirectoryName(path)!, "*.tmp").Length, "no temporary file left");
            A.Eq(0, Directory.GetFiles(Path.GetDirectoryName(path)!, ".settings-*").Length, "no temporary file left");
            var bytes = File.ReadAllBytes(path);
            A.False(bytes.Length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB, "no BOM");
#if NET7_0_OR_GREATER
            if (!OperatingSystem.IsWindows())
                A.Eq(UnixFileMode.UserRead | UnixFileMode.UserWrite, File.GetUnixFileMode(path), "file mode 0600");
#endif
            // Language alone keeps the rest.
            new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.FR).SaveLanguage(AppLanguage.FR);
            var r2 = new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.EN).Load();
            A.Eq(AppLanguage.FR, r2.Language);
            A.Eq(Address, r2.HomeAddress);
            // Reset deletes the file.
            new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.FR).Reset();
            A.False(File.Exists(path), "file removed by reset");
        }
        finally
        {
            Directory.Delete(dir, recursive: true);
        }
    }

    [Test]
    public static void BrokenOrForeignSettingsFileReadsAsDefaults()
    {
        var dir = TempDir();
        try
        {
            var path = Path.Combine(dir, "settings.json");
            foreach (var content in new[] { "", "{", "[1,2]", "{\"settings.homeAddress\": 3, \"settings.useLocation\": \"yes\"}", "﻿{}" })
            {
                File.WriteAllText(path, content, new System.Text.UTF8Encoding(content.StartsWith('﻿')));
                A.Eq(new UserSettings(Language: AppLanguage.EN), new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.EN).Load(), $"<{content}>");
            }
            File.WriteAllBytes(path, Enumerable.Repeat((byte)' ', Json.MaxFileBytes + 1).ToArray());
            A.Eq(new UserSettings(), new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.FR).Load(), "oversized");
            // Saving over a broken file replaces it with a valid one.
            new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.FR).Save(new UserSettings(Address));
            A.Eq(Address, new SettingsStore(new JsonFileKeyValueStore(path), AppLanguage.FR).Load().HomeAddress);
        }
        finally
        {
            Directory.Delete(dir, recursive: true);
        }
    }

    [Test]
    public static void DefaultPathIsPerUserLocalAppData()
    {
        var p = JsonFileKeyValueStore.DefaultPath();
        A.True(p.EndsWith(Path.Combine("MetroPocket", "settings.json"), StringComparison.Ordinal), "ends with MetroPocket/settings.json");
        A.True(p.StartsWith(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), StringComparison.Ordinal), "under LocalApplicationData");
    }
}

public static class L10nTests
{
    private static L10n Fr => Repo.L(AppLanguage.FR);
    private static L10n En => Repo.L(AppLanguage.EN);

    [Test]
    public static void SameKeysInBothLanguagesAndNoEmptyValue()
    {
        var f = Repo.Tables[AppLanguage.FR];
        var e = Repo.Tables[AppLanguage.EN];
        A.True(f.Count > 100, $"fr keys {f.Count}");
        A.SetEq(f.Keys, e.Keys, "keys");
        foreach (var kv in f.Concat(e)) A.True(kv.Value.Length > 0, kv.Key);
    }

    [Test]
    public static void PlaceholdersMatchBetweenLanguages()
    {
        var re = new Regex("\\{\\w+\\}");
        var f = Repo.Tables[AppLanguage.FR];
        var e = Repo.Tables[AppLanguage.EN];
        foreach (var k in f.Keys)
            A.SetEq(re.Matches(f[k]).Select(m => m.Value), re.Matches(e[k]).Select(m => m.Value), k);
    }

    [Test]
    public static void AccentsArePreserved()
    {
        A.Eq("Réglages", Fr.T("sSettings"));
        A.Eq("Prépare-toi !", Fr.T("b_READY"));
        A.True(Fr.T("lateBy").Contains("Départ conseillé dépassé"));
        A.Eq("Métro Pocket", Fr.T("appName"));
    }

    [Test]
    public static void EveryStateReasonAndScenarioIsTranslated()
    {
        foreach (var l in new[] { Fr, En })
        {
            foreach (var s in MochiStates.All) A.True(l.Has("b_" + s.Raw()), "b_" + s.Raw());
            foreach (var r in UnknownReasons.All) A.True(l.Has("r_" + r.Raw()), "r_" + r.Raw());
            foreach (var sc in DemoScenario.All) A.True(l.Has("sc_" + sc.Id), "sc_" + sc.Id);
        }
        A.Eq("Attrapable", Fr.CatchLabel(CatchStatus.Catchable));
        A.Eq("Tight", En.CatchLabel(CatchStatus.Tight));
        A.Eq("Trop tard", Fr.CatchLabel(CatchStatus.TooLate));
    }

    [Test]
    public static void MarginTextsMatchTheRules()
    {
        A.True(Fr.T("margin").Contains($"{Rules.RecommendedMarginMinutes} min"));
        A.True(En.T("margin").Contains($"{Rules.RecommendedMarginMinutes}-min"));
        A.Eq("Catchable = walk + 2-min margin.", En.T("catchRule", new Dictionary<string, string> { ["m"] = Rules.CatchMarginMinutes.ToString(System.Globalization.CultureInfo.InvariantCulture) }));
    }

    [Test]
    public static void UnavailableSearchIsExplained()
    {
        A.Eq("Recherche indisponible", Fr.T("searchUnavailable"));
        A.Eq("Search unavailable", En.T("searchUnavailable"));
        A.True(Fr.T("searchHow").Contains("pas encore connectée"));
        A.True(Fr.T("searchHow").Contains("puis enregistre"));
        A.True(En.T("searchHow").Contains("then save"));
    }

    [Test]
    public static void PluralTransfers()
    {
        A.Eq("1 correspondance", Fr.Transfers(1));
        A.Eq("2 transfers", En.Transfers(2));
        A.Eq("Direct", En.Transfers(0));
    }

    [Test]
    public static void MissingKeyReturnsTheKey()
    {
        A.Eq("no_such_key", Fr.T("no_such_key"));
        A.True(Fr.T("sHome") != En.T("sHome"));
    }
}

public static class MochiSpriteTests
{
    [Test]
    public static void PortMatchesThePrototypeCellByCell()
    {
        var golden = (Dictionary<string, object>)Json.Parse(Repo.Text("apps/macos/Tests/MetroPocketUITests/Golden/mochi-v2-cells.json"));
        A.Eq(6, golden.Count);
        foreach (var s in MochiStates.All)
        {
            var frames = MochiSprite.Frames(s);
            A.Eq(2, frames.Count, s.Raw());
            var g = (List<object>)golden[s.Raw()];
            for (var i = 0; i < 2; i++)
            {
                var mine = frames[i].Select(c => $"{c.X},{c.Y},{c.InkChar}");
                var theirs = ((List<object>)g[i]).Cast<string>();
                A.SetEq(theirs, mine, $"{s.Raw()} frame {i}");
            }
        }
    }

    [Test]
    public static void FramesDifferAndStayInsideTheViewBox()
    {
        var sigs = new HashSet<string>();
        foreach (var s in MochiStates.All)
        {
            var f = MochiSprite.Frames(s);
            A.False(new HashSet<Cell>(f[0]).SetEquals(f[1]), $"{s} has no animation");
            foreach (var c in f[0].Concat(f[1]))
            {
                A.True(c.X >= MochiSprite.VbMinX && c.X < MochiSprite.VbMinX + MochiSprite.VbWidth, $"{s} x {c.X}");
                A.True(c.Y >= MochiSprite.VbMinY && c.Y < MochiSprite.VbMinY + MochiSprite.VbHeight, $"{s} y {c.Y}");
            }
            sigs.Add(string.Join(";", f[0].Select(c => $"{c.X},{c.Y},{c.InkChar}").OrderBy(x => x, StringComparer.Ordinal)));
        }
        A.Eq(6, sigs.Count, "every state looks different");
    }

    [Test]
    public static void PixelIconsAreSevenBySeven()
    {
        foreach (var kv in PixelIcons.Grids)
        {
            A.Eq(7, kv.Value.Length, kv.Key);
            foreach (var row in kv.Value) A.Eq(7, row.Length, kv.Key);
            A.True(PixelIcons.Cells(kv.Key).Count > 0, kv.Key);
        }
    }
}

public static class TimelineTests
{
    [Test]
    public static void NormalRouteRowsMatchThePrototypeOrder()
    {
        var en = Repo.L(AppLanguage.EN);
        var rows = TimelineRow.Build(Repo.Fixture("normal").Journey!, en, "Current location");
        A.Eq("pin,walk,station,metro,station,transfer,station,rer,station,walk,home", string.Join(",", rows.Select(r => r.Icon)));
        A.Eq("00:12", ServiceTime.Hm(rows[0].Time!.Value));
        A.Eq("00:46", ServiceTime.Hm(rows[rows.Count - 1].Time!.Value));
        A.Eq("Transfer · 7 min", rows[5].Title);
        A.Eq("Walk 4 min + wait 3 min", rows[5].Subtitle);
        A.Eq("9 stops · 15 min", rows[3].Subtitle);
        A.Eq("1 stop · 3 min", rows[7].Subtitle);
        A.Eq("Home · Vincennes", rows[rows.Count - 1].Subtitle);
        A.True(rows[2].ChipInSubtitle && rows[2].Line == "M6");
    }
}
