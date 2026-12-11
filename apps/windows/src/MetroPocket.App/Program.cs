// Entry point: parses the command line and checks the bundled data BEFORE any window exists, so a bad option or a
// missing data folder ends with "ERROR: …" and a non-zero exit code instead of an empty window.
// Exit codes: 0 normal close, 1 data/fonts problem, 2 bad option.
using System;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Threading;
using MetroPocket.Core;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;

namespace MetroPocket.App;

public sealed record AppOptions(
    DemoScenario Scenario,
    AppLanguage? Language,
    int Width,
    int Height,
    string DataDir,
    string SettingsPath,
    bool Reset,
    Screen Screen = Screen.Home,
    bool Pause = false,
    bool NoAnimation = false)
{
    public const string Usage =
        "Usage: MetroPocket [--scenario=ID] [--lang=fr|en] [--screen=home|route|settings] [--pause] [--reset]\n" +
        "                   [--size=WxH] [--no-animation] [--data-dir=DIR] [--settings=FILE] [--help]";

    /// <summary>Returns the options, or an error message for a bad option.</summary>
    public static (AppOptions? Options, string? Error) Parse(string[] args)
    {
        var scenario = DemoScenario.Default;
        AppLanguage? lang = null;
        int w = 1000, h = 700;
        var dataDir = Path.Combine(AppContext.BaseDirectory, "share");
        var settings = JsonFileKeyValueStore.DefaultPath();
        var reset = false;
        var screen = Screen.Home;
        bool pause = false, noAnimation = false;
        foreach (var a in args)
        {
            var eq = a.IndexOf('=');
            var key = eq < 0 ? a : a.Substring(0, eq);
            var val = eq < 0 ? null : a.Substring(eq + 1);
            switch (key)
            {
                case "--scenario":
                    var named = val is null ? null : DemoScenario.Named(val);
                    if (named is null) return (null, $"unknown scenario (valid: {string.Join(", ", DemoScenario.All.Select(s => s.Id))})");
                    scenario = named;
                    break;
                case "--lang":
                    lang = AppLanguages.Of(val);
                    if (lang is null) return (null, "--lang must be fr or en");
                    break;
                case "--size":
                    var parts = (val ?? "").Split('x');
                    if (parts.Length != 2
                        || !int.TryParse(parts[0], NumberStyles.None, CultureInfo.InvariantCulture, out w)
                        || !int.TryParse(parts[1], NumberStyles.None, CultureInfo.InvariantCulture, out h)
                        || w < 320 || h < 400 || w > 4000 || h > 4000)
                        return (null, "--size must be WxH between 320x400 and 4000x4000");
                    break;
                case "--data-dir":
                    if (string.IsNullOrEmpty(val)) return (null, "--data-dir needs a folder");
                    dataDir = Path.GetFullPath(val);
                    break;
                case "--settings":
                    if (string.IsNullOrEmpty(val)) return (null, "--settings needs a file");
                    settings = Path.GetFullPath(val);
                    break;
                case "--reset":
                    if (val != null) return (null, "--reset takes no value");
                    reset = true;
                    break;
                case "--pause":
                    if (val != null) return (null, "--pause takes no value");
                    pause = true;
                    break;
                case "--no-animation":
                    if (val != null) return (null, "--no-animation takes no value");
                    noAnimation = true;
                    break;
                case "--screen":
                    if (val is "home") screen = Screen.Home;
                    else if (val is "route") screen = Screen.Route;
                    else if (val is "settings") screen = Screen.Settings;
                    else return (null, "--screen must be home, route or settings");
                    break;
                default:
                    return (null, $"unknown option {key}");
            }
        }
        return (new AppOptions(scenario, lang, w, h, dataDir, settings, reset, screen, pause, noAnimation), null);
    }
}

public static class Program
{
    [STAThread]
    public static int Main(string[] args)
    {
        if (Array.IndexOf(args, "--help") >= 0)
        {
            Console.Out.WriteLine(AppOptions.Usage);
            return 0;
        }
        var (options, error) = AppOptions.Parse(args);
        if (options is null)
            return Fail(2, error ?? "bad option");

        // Bundled data: translations and the chosen DEMO scenario must load, fonts must be present.
        try
        {
            var reader = DataDirectory.Reader(options.DataDir);
            L10n.Tables(reader("translations/strings.json"));
            new MockTransitDataProvider(reader, options.Scenario).LoadSnapshot();
            foreach (var f in new[] { "PixelifySans-wght.ttf", "PressStart2P-Regular.ttf" })
                if (!File.Exists(Path.Combine(AppContext.BaseDirectory, "Assets", "Fonts", f))) return Fail(1, $"font file missing: Assets/Fonts/{f}");
        }
        catch (Exception e)
        {
            return Fail(1, $"cannot load the bundled data ({e.GetType().Name}: {e.Message})");
        }

        if (options.Reset)
        {
            try
            {
                new SettingsStore(new JsonFileKeyValueStore(options.SettingsPath), AppLanguage.FR).Reset();
            }
            catch (Exception e)
            {
                return Fail(1, $"cannot reset the settings ({e.GetType().Name})");
            }
        }

        AppState state;
        try
        {
            state = new AppState(options.DataDir, options.SettingsPath, options.Scenario, options.Pause)
            {
                Screen = options.Screen,
                NoAnimation = options.NoAnimation,
            };
            if (options.Language is { } lang) state.SetLanguage(lang, persist: false); // this run only
        }
        catch (Exception e)
        {
            return Fail(1, $"cannot load the app data ({e.GetType().Name}: {e.Message})");
        }

        TestLog.Write($"start pid={Environment.ProcessId} scenario={options.Scenario.Id} size={options.Width}x{options.Height}");
        WinRT.ComWrappersSupport.InitializeComWrappers();
        Application.Start(startParams =>
        {
            var context = new DispatcherQueueSynchronizationContext(DispatcherQueue.GetForCurrentThread());
            SynchronizationContext.SetSynchronizationContext(context);
            // The App instance is kept alive by WinUI (Application.Current) once constructed.
            _ = new App(options, state);
        });
        TestLog.Write("exit=0");
        return 0;
    }

    private static int Fail(int code, string message)
    {
        // A GUI app has no console of its own; stderr reaches the caller when it is redirected (tests, scripts).
        Console.Error.WriteLine($"ERROR: {message}");
        TestLog.Write($"ERROR: {message}");
        TestLog.Write($"exit={code}");
        return code;
    }
}

/// <summary>
/// Test log (MP_TEST_LOG=path): one "key=value" line per event, for the UI automation script.
/// Never contains the address or any setting value, only lengths and states.
/// </summary>
public static class TestLog
{
    private static readonly string? Path = Environment.GetEnvironmentVariable("MP_TEST_LOG");
    private static readonly object Gate = new();

    public static void Write(string line)
    {
        if (string.IsNullOrEmpty(Path)) return;
        lock (Gate)
        {
            try
            {
                File.AppendAllText(Path, $"{DateTimeOffset.UtcNow:HH:mm:ss.fff} {line}{Environment.NewLine}");
            }
            catch (IOException)
            {
                // The log is a test aid only; never crash the app because of it.
            }
        }
    }
}
