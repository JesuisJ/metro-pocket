// App state (port of the Linux app_state.c / Android AppModel). One DEMO clock drives countdown, Mochi and badges.
// The address is kept only in the local settings file and is never written to the test log.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using MetroPocket.Core;

namespace MetroPocket.App;

public enum Screen { Home, Route, Settings }

/// <summary>DESIGN.md: &lt; 720 single column + bottom tabs, ≥ 720 LCD | cards + top tabs, ≥ 1100 two card columns + route strip.</summary>
public enum Layout { Narrow, Regular, Wide }

public sealed class AppState
{
    public const int BreakTwoColumn = 720;
    public const int BreakWide = 1100;

    private static readonly TransitScenario ErrorScenario = new(1, "error", null, DataSource.Prim, ServiceTime.ZoneId, null, null,
        DataCondition.ApiError, new Place(PlaceKind.Origin), null, null, Array.Empty<Checkpoint>());

    private readonly ResourceReader _reader;
    private readonly IReadOnlyDictionary<AppLanguage, IReadOnlyDictionary<string, string>> _tables;
    private readonly SettingsStore _store;

    public AppState(string dataDir, string settingsPath, DemoScenario scenario, bool paused)
    {
        _reader = DataDirectory.Reader(dataDir);
        _tables = L10n.Tables(_reader("translations/strings.json"));
        DefaultLanguage = AppLanguages.SystemDefault(new[] { CultureInfo.CurrentUICulture.Name });
        _store = new SettingsStore(new JsonFileKeyValueStore(settingsPath), DefaultLanguage);
        Settings = _store.Load();
        Draft = Settings;
        Scenario = scenario;
        LoadScenario(scenario, paused);
    }

    public AppLanguage DefaultLanguage { get; }
    /// <summary>Saved settings (what the app uses).</summary>
    public UserSettings Settings { get; private set; }
    /// <summary>Settings form being edited (Save); the language applies at once.</summary>
    public UserSettings Draft { get; set; }
    /// <summary>"Saved" feedback, cleared by the next edit.</summary>
    public string? Toast { get; set; }
    public DemoScenario Scenario { get; private set; }
    /// <summary>Null when the fixture could not be loaded (shown as UNKNOWN, never a silent fallback).</summary>
    public TransitScenario? Snapshot { get; private set; }
    public string? LoadError { get; private set; }
    public DemoClock Clock { get; private set; } = DemoClock.Start(null, DateTimeOffset.UtcNow, false);
    public Screen Screen { get; set; } = Screen.Home;
    public bool NoAnimation { get; set; }

    public L10n L => new(Settings.Language, _tables[Settings.Language]);

    public void LoadScenario(DemoScenario sc, bool? paused = null)
    {
        var keep = paused ?? Clock.IsPaused;
        Scenario = sc;
        Snapshot = null;
        LoadError = null;
        try
        {
            // No PRIM key is ever read for a request: PRIM is on hold, the factory returns the stub that throws.
            var env = new Dictionary<string, string>();
            foreach (DictionaryEntry e in Environment.GetEnvironmentVariables())
                if (e.Key is "PRIM_API_KEY" or "METRO_POCKET_DEMO") env[(string)e.Key] = (string?)e.Value ?? "";
            var provider = ProviderFactory.Make(env, _reader, sc);
            Snapshot = provider is MockTransitDataProvider m ? m.LoadSnapshot() : provider.HomeScenario(new Place(PlaceKind.Origin));
        }
        catch (Exception e) when (e is ProviderError or JsonException or System.IO.IOException or ArgumentException)
        {
            LoadError = e.Message;
            Console.Error.WriteLine($"ERROR: {e.Message}");
        }
        Clock = DemoClock.Start(Snapshot?.Now, DateTimeOffset.UtcNow, keep);
    }

    public DateTimeOffset? DemoNow => Clock.Now(DateTimeOffset.UtcNow);

    public HomeStatus Status()
    {
        if (Snapshot is not { } s) return HomeStatusEngine.Compute(ErrorScenario, null);
        var real = DateTimeOffset.UtcNow;
        // The Mock "refreshes" with the running clock, so its data age stays the one of the fixture.
        DateTimeOffset? fetched = s.FetchedAt?.AddMilliseconds(Clock.ElapsedMs(real));
        return HomeStatusEngine.Compute(s, Clock.Now(real), fetched);
    }

    public string Origin =>
        !Settings.UseLocation && Settings.ManualStation.Length > 0 ? Settings.ManualStation : L.T("here");

    public bool Unsaved =>
        Draft.HomeAddress != Settings.HomeAddress || Draft.UseLocation != Settings.UseLocation || Draft.ManualStation != Settings.ManualStation;

    public void Save()
    {
        _store.Save(Draft with { Language = Settings.Language });
        Settings = _store.Load();
        Draft = Settings;
        Toast = L.T("saved");
    }

    public void SetLanguage(AppLanguage lang, bool persist)
    {
        Settings = Settings with { Language = lang };
        Draft = Draft with { Language = lang };
        if (persist) _store.SaveLanguage(lang);
        Toast = null;
    }

    public void TogglePause()
    {
        var real = DateTimeOffset.UtcNow;
        Clock = Clock.IsPaused ? Clock.Resumed(real) : Clock.Paused(real);
    }

    public void RestartTime() => LoadScenario(Scenario);

    /// <summary>The DEMO badge is mandatory for Mock data; no setting can hide it.</summary>
    public bool ShowsDemo => Snapshot is null || Snapshot.Source != DataSource.Prim;

    /// <summary>System "Animation effects" off (Settings → Accessibility) or --no-animation → static first frame.</summary>
    public bool Animations => !NoAnimation && UiSettings.AnimationsEnabled;

    private static readonly Windows.UI.ViewManagement.UISettings UiSettings = new();
}
