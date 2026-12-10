// Data providers (same interface name on all 5 platforms, docs/ARCHITECTURE.md). Port of the Kotlin `Providers.kt`.
// No networking anywhere: the Mock provider reads the bundled shared fixtures, the PRIM provider is a stub on hold.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace MetroPocket.Core;

/// <summary>Reads a bundled shared file by relative path ("fixtures/normal.json", "translations/strings.json").</summary>
public delegate string ResourceReader(string path);

public abstract class ProviderError : Exception
{
    protected ProviderError(string message) : base(message) { }

    /// <summary>PRIM is on hold: no key, no request is ever sent.</summary>
    public sealed class NotConfigured : ProviderError { public NotConfigured() : base("notConfigured") { } }
    public sealed class NotSupported : ProviderError { public NotSupported() : base("notSupported") { } }
    public sealed class ScenarioNotFound : ProviderError { public ScenarioNotFound(string name) : base($"scenarioNotFound({name})") { } }
    public sealed class Decoding : ProviderError { public Decoding(string detail) : base($"decoding({detail})") { } }
}

public readonly record struct Coordinate(double Latitude, double Longitude);

public interface ITransitDataProvider
{
    DataSource Source { get; }
    IReadOnlyList<Place> SearchPlaces(string query);
    IReadOnlyList<Place> NearbyStops(Coordinate around);
    /// <summary>The last possible route home, plus next departures at the first boarding stop.</summary>
    TransitScenario HomeScenario(Place from);
}

/// <summary>
/// DEMO scenarios of the Demo tools. The six Mochi states come from the `normal` fixture
/// (different "now"), except UNKNOWN which uses the `unknown` fixture.
/// </summary>
public sealed record DemoScenario(string Id, string Fixture, string? CheckpointLabel)
{
    public static readonly IReadOnlyList<DemoScenario> MochiStatesList = MochiStates.All
        .Select(s => s == MochiState.UNKNOWN ? new DemoScenario(s.Raw(), "unknown", "UNKNOWN") : new DemoScenario(s.Raw(), "normal", s.Raw()))
        .ToList();

    public static readonly IReadOnlyList<DemoScenario> Situations = new[]
    {
        "after-midnight", "dst-spring", "dst-autumn", "transfer-fail", "no-route", "permission-denied", "api-error", "stale-data",
    }.Select(id => new DemoScenario(id, id, null)).ToList();

    public static readonly IReadOnlyList<DemoScenario> All = MochiStatesList.Concat(Situations).ToList();

    /// <summary>READY 23:49, same as the approved prototype.</summary>
    public static readonly DemoScenario Default = MochiStatesList[1];

    public static DemoScenario? Named(string id) => All.FirstOrDefault(s => string.Equals(s.Id, id, StringComparison.OrdinalIgnoreCase));
}

/// <summary>Reads shared/test-fixtures JSON bundled with the app. Never touches the network. Always DEMO.</summary>
public sealed class MockTransitDataProvider : ITransitDataProvider
{
    public static readonly IReadOnlyList<string> FixtureNames = new[]
    {
        "normal", "after-midnight", "dst-spring", "dst-autumn", "transfer-fail",
        "no-route", "permission-denied", "api-error", "stale-data", "unknown",
    };

    private readonly ResourceReader _reader;
    public DemoScenario Scenario { get; }
    public DataSource Source => DataSource.Demo;

    public MockTransitDataProvider(ResourceReader reader, DemoScenario? scenario = null)
    {
        _reader = reader;
        Scenario = scenario ?? DemoScenario.Default;
    }

    /// <summary>The scenario snapshot with its reference "now" (checkpoint time for the Mochi review states).</summary>
    public TransitScenario LoadSnapshot()
    {
        var s = LoadFixture(_reader, Scenario.Fixture);
        var cp = Scenario.CheckpointLabel is { } l ? s.Checkpoints.FirstOrDefault(c => c.Label == l) : null;
        if (cp != null)
            s = s with { Now = cp.Now, FetchedAt = s.FetchedAt != null && s.Id == "normal" ? cp.Now : s.FetchedAt };
        return s;
    }

    public IReadOnlyList<Place> SearchPlaces(string query) => throw new ProviderError.NotSupported(); // not connected (DEMO)
    public IReadOnlyList<Place> NearbyStops(Coordinate around) => throw new ProviderError.NotSupported(); // not connected (DEMO)
    public TransitScenario HomeScenario(Place from) => LoadSnapshot();

    public static TransitScenario LoadFixture(ResourceReader reader, string name)
    {
        string text;
        try
        {
            text = reader($"fixtures/{name}.json");
        }
        catch (Exception)
        {
            throw new ProviderError.ScenarioNotFound(name);
        }
        try
        {
            // Mock data is DEMO by definition, whatever the file says.
            return TransitScenario.Decode(text) with { Source = DataSource.Demo };
        }
        catch (Exception e)
        {
            throw new ProviderError.Decoding($"{name}: {e.Message}");
        }
    }
}

/// <summary>PRIM is on hold (Issues #21–#22). This stub never sends a request and always reports NotConfigured.</summary>
public sealed class PrimTransitDataProvider : ITransitDataProvider
{
    public DataSource Source => DataSource.Prim;
    public IReadOnlyList<Place> SearchPlaces(string query) => throw new ProviderError.NotConfigured();
    public IReadOnlyList<Place> NearbyStops(Coordinate around) => throw new ProviderError.NotConfigured();
    public TransitScenario HomeScenario(Place from) => throw new ProviderError.NotConfigured();
}

public static class ProviderFactory
{
    public enum Choice { Mock, Prim }

    /// <summary>No key or METRO_POCKET_DEMO=1 → Mock. A PRIM failure is never silently replaced by Mock.</summary>
    public static Choice Choose(IReadOnlyDictionary<string, string> environment)
    {
        var key = environment.TryGetValue("PRIM_API_KEY", out var k) ? k.Trim() : "";
        var demo = environment.TryGetValue("METRO_POCKET_DEMO", out var d) && d == "1";
        return demo || key.Length == 0 ? Choice.Mock : Choice.Prim;
    }

    /// <summary>While PRIM is on hold the app always builds the Mock provider; PRIM would return the stub.</summary>
    public static ITransitDataProvider Make(IReadOnlyDictionary<string, string> environment, ResourceReader reader, DemoScenario? scenario = null) =>
        Choose(environment) == Choice.Mock ? new MockTransitDataProvider(reader, scenario) : new PrimTransitDataProvider();
}

/// <summary>
/// Reads the shared files copied next to the app (share/fixtures, share/translations, share/tokens).
/// Only relative paths of the known folders are accepted (no "..", no absolute path).
/// </summary>
public static class DataDirectory
{
    private static readonly string[] Allowed = { "fixtures/", "translations/", "tokens/" };

    public static ResourceReader Reader(string dataDir) => rel =>
    {
        if (rel.Contains("..") || Path.IsPathRooted(rel) || !Allowed.Any(rel.StartsWith))
            throw new ArgumentException($"unknown resource {rel}");
        return Json.ReadTextFile(Path.Combine(dataDir, rel.Replace('/', Path.DirectorySeparatorChar)));
    };
}
