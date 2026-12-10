// Strict JSON, decoding errors and file limits. Same bad inputs as the Linux core tests (apps/linux/tests/test_core.c).
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using MetroPocket.Core;

namespace MetroPocket.Core.Tests;

public static class JsonTests
{
    [Test]
    public static void ParsesValuesAndEscapes()
    {
        var o = (Dictionary<string, object>)Json.Parse("{\"a\":[1,2.5,true,null],\"b\":\"é\\n\\\"x\\\"\",\"c\":\"\\u00e9\\ud83d\\ude00\"}");
        var a = (List<object>)o["a"];
        A.Eq(4, a.Count);
        A.Eq<object>(1L, a[0], "int is long");
        A.Eq<object>(2.5, a[1]);
        A.Eq<object>(true, a[2]);
        A.True(ReferenceEquals(JsonNull.Instance, a[3]), "null");
        A.Eq("é\n\"x\"", (string)o["b"]);
        A.Eq("é😀", (string)o["c"]);
    }

    [Test]
    public static void RejectsGarbage()
    {
        var bad = new[]
        {
            "", "   ", "\n\t ",                                     // empty JSON
            "\"\\uZZZZ\"", "\"\\u12\"", "\"\\u\"", "\"\\u00e\"",    // bad \u escapes
            "\"\\ud800\"", "\"\\udc00\"", "\"\\ud800\\u0041\"",     // lone / unpaired surrogates
            "\"\\u0000\"", "\"\\x\"", "\"a\tb\"",                   // NUL, unknown escape, raw control character
            "{", "[1,]", "{\"a\" 1}", "tru", "\"x", "1 2", "[1 2]", "{\"a\":1,}", "01", "1.", "-", ".5", "1e", "+1",
            "{'a':1}", "[1]x", "\"\ud800\"",                         // single quotes, trailing data, raw lone surrogate
        };
        for (var i = 0; i < bad.Length; i++)
            A.Throws<JsonException>(() => Json.Parse(bad[i]), $"bad #{i} <{bad[i]}>");
        // Byte-level inputs: BOM and invalid UTF-8 are refused before parsing.
        A.Throws<JsonException>(() => Json.ParseUtf8(new byte[] { 0xEF, 0xBB, 0xBF, (byte)'{', (byte)'}' }), "BOM");
        A.Throws<JsonException>(() => Json.ParseUtf8(new byte[] { (byte)'"', 0xC3, 0x28, (byte)'"' }), "invalid UTF-8");
        A.Eq<object>(1L, Json.ParseUtf8(Encoding.UTF8.GetBytes("1")));
    }

    [Test]
    public static void NestingLimitIs64()
    {
        var ok = new string('[', Json.MaxDepth) + new string(']', Json.MaxDepth);
        Json.Parse(ok);
        var deep = "[" + ok + "]";
        A.Throws<JsonException>(() => Json.Parse(deep), "65 levels");
        var deepObj = string.Concat(Enumerable.Repeat("{\"a\":", 65)) + "1" + new string('}', 65);
        A.Throws<JsonException>(() => Json.Parse(deepObj), "65 object levels");
    }

    [Test]
    public static void ScenarioDecodeErrorsAreClean()
    {
        var cases = new[]
        {
            "",
            "[]",
            "{\"id\":",
            "{\"schemaVersion\":1}",
            "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"fake\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\"}",
            "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\",\"now\":\"23:49\"}",
            "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\"," +
            "\"journey\":{\"departure\":\"2026-11-28T00:12:00+01:00\",\"arrival\":\"2026-11-28T00:46:00+01:00\",\"isLastOfService\":true," +
            "\"legs\":[{\"mode\":\"walk\",\"from\":{\"kind\":\"origin\",\"name\":\"A\"},\"to\":{\"kind\":\"stop\",\"name\":\"B\"}," +
            "\"departure\":\"2026-11-28T00:12:00+01:00\",\"arrival\":\"bad\"}]}}",
            "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\"," +
            "\"nextDepartures\":{\"line\":\"M6\",\"mode\":\"metro\",\"stop\":\"A\",\"direction\":\"B\",\"walkMinutes\":3," +
            "\"track\":[\"A\",\"B\"],\"times\":[\"2026-11-28T00:12:00+01:00\",\"nope\"]}}",
            "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\"," +
            "\"checkpoints\":[{\"mochi\":\"READY\"},{\"mochi\":\"HAPPY\"}]}",
            "{\"schemaVersion\":1,\"id\":\"x\",\"source\":\"demo\",\"timeZone\":\"Europe/Paris\",\"condition\":\"ok\"," +
            "\"nextDepartures\":{\"line\":\"M6\",\"mode\":\"metro\",\"stop\":\"A\",\"direction\":\"B\",\"walkMinutes\":3,\"times\":[1]}}",
        };
        for (var i = 0; i < cases.Length; i++)
            A.Throws<JsonException>(() => TransitScenario.Decode(cases[i]), $"case #{i}");
    }

    [Test]
    public static void FileSizeLimitUtf8AndMissing()
    {
        var dir = Path.Combine(Path.GetTempPath(), "mp-test-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(dir);
        try
        {
            var big = Path.Combine(dir, "big.json");
            File.WriteAllBytes(big, Enumerable.Repeat((byte)' ', Json.MaxFileBytes + 1).ToArray());
            A.Throws<IOException>(() => Json.ReadTextFile(big), "too big");
            var latin1 = Path.Combine(dir, "latin1.json");
            File.WriteAllBytes(latin1, new byte[] { (byte)'{', (byte)'"', (byte)'a', (byte)'"', (byte)':', (byte)'"', 0xE9, (byte)'"', (byte)'}' });
            A.Throws<IOException>(() => Json.ReadTextFile(latin1), "latin-1");
            A.Throws<FileNotFoundException>(() => Json.ReadTextFile(Path.Combine(dir, "missing.json")), "missing");
            var ok = Path.Combine(dir, "ok.json");
            File.WriteAllText(ok, "{\"a\":\"é\"}", new UTF8Encoding(false));
            A.Eq("{\"a\":\"é\"}", Json.ReadTextFile(ok));
        }
        finally
        {
            Directory.Delete(dir, recursive: true);
        }
    }

    [Test]
    public static void FlatObjectWriterRoundTrips()
    {
        var values = new Dictionary<string, object>
        {
            ["s"] = "8 rue de l'Exemple-Côté \"B\"\\ 94300 Vincennes\n\t😀 ç ô é",
            ["ctl"] = "a\u0001b",
            ["t"] = true,
            ["f"] = false,
        };
        var text = Json.WriteFlatObject(values);
        var back = (Dictionary<string, object>)Json.Parse(text);
        foreach (var kv in values) A.Eq(kv.Value, back[kv.Key], kv.Key);
        A.Throws<ArgumentException>(() => Json.WriteFlatObject(new Dictionary<string, object> { ["n"] = 1 }), "number value");
        // A lone surrogate is escaped on writing and refused on reading (never silently changed).
        A.Throws<JsonException>(() => Json.Parse(Json.WriteFlatObject(new Dictionary<string, object> { ["x"] = "\ud800" })), "lone surrogate");
    }
}
