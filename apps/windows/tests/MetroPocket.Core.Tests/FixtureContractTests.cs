// Shared data contract and the 10 shared fixtures, same checks as the Swift / Kotlin / C FixtureContract tests.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using MetroPocket.Core;

namespace MetroPocket.Core.Tests;

/// <summary>
/// Minimal JSON Schema (2020-12 subset) validator, same rules as the Swift / Kotlin test helpers:
/// type, const, enum, required, properties, items, minItems, pattern, minimum, oneOf, $ref, format date-time.
/// </summary>
public sealed class MiniSchema
{
    private readonly Dictionary<string, object> _root;
    public MiniSchema(Dictionary<string, object> root) { _root = root; }

    public List<string> Validate(object? value, Dictionary<string, object> schema, string path = "$")
    {
        var errs = new List<string>();
        if (schema.TryGetValue("$ref", out var refObj) && refObj is string r)
        {
            var name = r.Replace("#/$defs/", "");
            if (_root.TryGetValue("$defs", out var defs) && defs is Dictionary<string, object> d && d.TryGetValue(name, out var s) && s is Dictionary<string, object> sd)
                return Validate(value, sd, path);
            errs.Add($"{path}: bad ref {r}");
            return errs;
        }
        if (schema.TryGetValue("oneOf", out var oneOf) && oneOf is List<object> one)
        {
            var ok = one.Count(x => Validate(value, (Dictionary<string, object>)x, path).Count == 0);
            if (ok != 1) errs.Add($"{path}: oneOf matched {ok}");
            return errs;
        }
        if (schema.TryGetValue("const", out var c) && !Equals(c, value)) errs.Add($"{path}: const {c} != {value}");
        if (schema.TryGetValue("enum", out var e) && e is List<object> en && (value is not string vs || !en.Contains(vs)))
            errs.Add($"{path}: {value} not in enum");
        if (schema.TryGetValue("type", out var t))
        {
            var types = t is List<object> tl ? tl.Cast<string>().ToList() : new List<string> { (string)t };
            if (!types.Any(x => Matches(value, x)))
            {
                errs.Add($"{path}: expected {string.Join("|", types)}");
                return errs;
            }
        }
        if (value is string str)
        {
            if (schema.TryGetValue("format", out var f) && (string)f == "date-time" && ServiceTime.ParseIso(str) == null)
                errs.Add($"{path}: bad date-time");
            if (schema.TryGetValue("pattern", out var p) && !Regex.IsMatch(str, (string)p)) errs.Add($"{path}: pattern");
        }
        if (schema.TryGetValue("minimum", out var min) && value is long or double && Convert.ToDouble(value) < Convert.ToDouble(min))
            errs.Add($"{path}: minimum");
        if (value is Dictionary<string, object> o)
        {
            if (schema.TryGetValue("required", out var req) && req is List<object> rl)
                foreach (string k in rl) if (!o.ContainsKey(k)) errs.Add($"{path}: missing {k}");
            var props = schema.TryGetValue("properties", out var pr) && pr is Dictionary<string, object> pd ? pd : new Dictionary<string, object>();
            foreach (var kv in o)
                if (props.TryGetValue(kv.Key, out var ps) && ps is Dictionary<string, object> psd)
                    errs.AddRange(Validate(kv.Value is JsonNull ? null : kv.Value, psd, $"{path}.{kv.Key}"));
        }
        if (value is List<object> list)
        {
            if (schema.TryGetValue("minItems", out var mi) && mi is long m && list.Count < m) errs.Add($"{path}: minItems");
            if (schema.TryGetValue("items", out var it) && it is Dictionary<string, object> item)
                for (var i = 0; i < list.Count; i++) errs.AddRange(Validate(list[i] is JsonNull ? null : list[i], item, $"{path}[{i}]"));
        }
        return errs;
    }

    private static bool Matches(object? v, string type) => type switch
    {
        "null" => v is null || v is JsonNull,
        "string" => v is string,
        "boolean" => v is bool,
        "integer" => v is long,
        "number" => v is long || v is double,
        "object" => v is Dictionary<string, object>,
        "array" => v is List<object>,
        _ => false,
    };
}

public static class FixtureContractTests
{
    private static readonly IReadOnlyList<string> Names = MockTransitDataProvider.FixtureNames;
    private static Dictionary<string, object> Schema => (Dictionary<string, object>)Json.Parse(Repo.Text("shared/api-contracts/journey.schema.json"));

    [Test]
    public static void TenFixturesExistInShared()
    {
        var files = Directory.GetFiles(Repo.File("shared/test-fixtures"), "*.json").Select(Path.GetFileName).OrderBy(x => x, StringComparer.Ordinal).ToList();
        A.Eq(string.Join(",", Names.Select(n => n + ".json").OrderBy(x => x, StringComparer.Ordinal)), string.Join(",", files));
        A.Eq(10, files.Count);
    }

    [Test]
    public static void EveryFixtureMatchesTheSchema()
    {
        var schema = Schema;
        foreach (var n in Names)
        {
            var errors = new MiniSchema(schema).Validate(Json.Parse(Repo.Text($"shared/test-fixtures/{n}.json")), schema);
            A.True(errors.Count == 0, $"{n}: {string.Join("; ", errors)}");
        }
    }

    [Test]
    public static void SchemaValidatorRejectsBrokenData()
    {
        // Negative control: the validator must actually catch errors.
        var schema = Schema;
        var json = (Dictionary<string, object>)Json.Parse(Repo.Text("shared/test-fixtures/normal.json"));
        json["source"] = "fake";
        json.Remove("condition");
        ((Dictionary<string, object>)json["journey"])["departure"] = "00:12";
        var errors = new MiniSchema(schema).Validate(json, schema);
        A.True(errors.Count >= 3, string.Join("; ", errors));
    }

    [Test]
    public static void EveryFixtureDecodesAndIsDemo()
    {
        foreach (var n in Names)
        {
            var s = Repo.Fixture(n);
            A.Eq(n, s.Id);
            A.Eq(DataSource.Demo, s.Source, n);
            A.Eq("Europe/Paris", s.TimeZone, n);
            A.True(s.Checkpoints.Count > 0, n);
        }
    }

    [Test]
    public static void TokensMatchRulesAndPalette()
    {
        var tokens = (Dictionary<string, object>)Json.Parse(Repo.Text("shared/design-tokens/tokens.json"));
        var rules = (Dictionary<string, object>)tokens["rules"];
        A.Eq<object>((long)Rules.RecommendedMarginMinutes, rules["recommendedMarginMinutes"]);
        A.Eq<object>((long)Rules.CatchMarginMinutes, rules["catchMarginMinutes"]);
        A.Eq<object>((long)Rules.StaleAfterMinutes, rules["staleAfterMinutes"]);
        A.Eq<object>((long)Rules.IdleAboveMinutes, rules["mochiIdleAboveMinutes"]);
        A.Eq<object>((long)Rules.RunBelowMinutes, rules["mochiRunBelowMinutes"]);
        var frames = (Dictionary<string, object>)tokens["mochiFrameSeconds"];
        foreach (var s in MochiStates.All) A.Eq(s.FramePeriod(), Convert.ToDouble(frames[s.Raw()]), s.Raw());
        var colors = (Dictionary<string, object>)tokens["color"];
        A.SetEq(colors.Keys, DesignTokens.Colors.Keys, "color keys");
        foreach (var kv in colors) A.Eq(Convert.ToUInt32(((string)kv.Value).TrimStart('#'), 16), DesignTokens.Colors[kv.Key], kv.Key);
        foreach (var kv in (Dictionary<string, object>)tokens["radius"]) A.Eq((int)(long)kv.Value, DesignTokens.Radius[kv.Key], kv.Key);
        A.Eq<object>((long)DesignTokens.MinTarget, tokens["minTarget"]);
        A.Eq<object>((long)DesignTokens.BottomTabHeight, tokens["bottomTabHeight"]);
        foreach (var kv in (Dictionary<string, object>)tokens["type"]) A.Eq((int)(long)kv.Value, DesignTokens.Type[kv.Key], kv.Key);
    }

    [Test]
    public static void ValidJourneysHaveContiguousLegs()
    {
        foreach (var n in new[] { "normal", "after-midnight", "dst-spring", "dst-autumn", "stale-data" })
        {
            var j = A.NotNull(Repo.Fixture(n).Journey, n);
            A.Null(Rules.Validate(j), n);
            A.Eq(j.DurationMinutes, j.Legs.Sum(l => l.DurationMinutes), n);
        }
    }

    [Test]
    public static void FixturesContainNoPersonalData()
    {
        foreach (var n in Names)
        {
            var text = Repo.Text($"shared/test-fixtures/{n}.json");
            A.False(text.ToLowerInvariant().Contains("rue "), n);
            A.False(text.Contains("latitude"), n);
        }
    }
}
