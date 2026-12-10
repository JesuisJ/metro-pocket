// Strict JSON reader (RFC 8259) for the bundled shared files: fixtures, strings, tokens, settings.
// No dependency on purpose. Same acceptance rules as the Linux core (apps/linux/core/mp_json.c):
// empty input, bad or short \u escapes, lone/unpaired surrogates, \u0000, raw control characters,
// bad numbers, trailing data, a BOM, invalid UTF-8 and nesting deeper than 64 are all rejected.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;

namespace MetroPocket.Core;

/// <summary>JSON null (kept distinct from a missing key).</summary>
public sealed class JsonNull
{
    public static readonly JsonNull Instance = new();
    private JsonNull() { }
    public override string ToString() => "null";
}

public sealed class JsonException : Exception
{
    public JsonException(string message) : base(message) { }
}

/// <summary>Objects become Dictionary&lt;string, object&gt;, arrays List&lt;object&gt;, integers long, other numbers double.</summary>
public static class Json
{
    public const int MaxDepth = 64;
    /// <summary>Largest shared/settings file we read (same limit as Linux).</summary>
    public const int MaxFileBytes = 4 * 1024 * 1024;

    private static readonly UTF8Encoding StrictUtf8 = new(encoderShouldEmitUTF8Identifier: false, throwOnInvalidBytes: true);

    public static object Parse(string text)
    {
        if (text is null) throw new JsonException("no JSON text");
        var p = new Parser(text);
        p.Ws();
        if (p.I == text.Length) throw new JsonException("empty JSON");
        var v = p.Value();
        p.Ws();
        if (p.I != text.Length) throw new JsonException($"trailing data at {p.I}");
        return v;
    }

    /// <summary>Strict UTF-8 decoding first (invalid bytes and a BOM are refused), then <see cref="Parse(string)"/>.</summary>
    public static object ParseUtf8(byte[] bytes) => Parse(DecodeUtf8(bytes));

    public static string DecodeUtf8(byte[] bytes)
    {
        if (bytes.Length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF)
            throw new JsonException("UTF-8 BOM is not allowed");
        try
        {
            return StrictUtf8.GetString(bytes);
        }
        catch (DecoderFallbackException)
        {
            throw new JsonException("not valid UTF-8");
        }
    }

    /// <summary>Whole file as UTF-8 text, at most <see cref="MaxFileBytes"/>.</summary>
    public static string ReadTextFile(string path)
    {
        var info = new FileInfo(path);
        if (!info.Exists) throw new FileNotFoundException($"cannot read {info.Name}");
        if (info.Length > MaxFileBytes) throw new IOException($"{info.Name} is larger than {MaxFileBytes} bytes");
        var bytes = File.ReadAllBytes(path);
        if (bytes.Length > MaxFileBytes) throw new IOException($"{info.Name} is larger than {MaxFileBytes} bytes");
        try
        {
            return DecodeUtf8(bytes);
        }
        catch (JsonException)
        {
            throw new IOException($"{info.Name} is not UTF-8 text");
        }
    }

    /// <summary>Flat object writer for the settings file (string and bool values only).</summary>
    public static string WriteFlatObject(IEnumerable<KeyValuePair<string, object>> values)
    {
        var b = new StringBuilder("{\n");
        var first = true;
        foreach (var kv in values)
        {
            if (!first) b.Append(",\n");
            first = false;
            b.Append("  ");
            WriteString(b, kv.Key);
            b.Append(": ");
            switch (kv.Value)
            {
                case string s: WriteString(b, s); break;
                case bool v: b.Append(v ? "true" : "false"); break;
                default: throw new ArgumentException($"unsupported value for {kv.Key}");
            }
        }
        b.Append("\n}\n");
        return b.ToString();
    }

    private static void WriteString(StringBuilder b, string s)
    {
        b.Append('"');
        for (var i = 0; i < s.Length; i++)
        {
            var c = s[i];
            switch (c)
            {
                case '"': b.Append("\\\""); break;
                case '\\': b.Append("\\\\"); break;
                case '\n': b.Append("\\n"); break;
                case '\r': b.Append("\\r"); break;
                case '\t': b.Append("\\t"); break;
                default:
                    if (char.IsHighSurrogate(c) && i + 1 < s.Length && char.IsLowSurrogate(s[i + 1]))
                    {
                        b.Append(c).Append(s[++i]);
                    }
                    else if (c < 0x20 || char.IsSurrogate(c))
                    {
                        // Control characters are escaped; a lone surrogate is escaped too and then refused on reading.
                        b.Append("\\u").Append(((int)c).ToString("x4", CultureInfo.InvariantCulture));
                    }
                    else b.Append(c);
                    break;
            }
        }
        b.Append('"');
    }

    private sealed class Parser
    {
        private readonly string _s;
        public int I;
        private int _depth;

        public Parser(string s) { _s = s; }

        private char? At(int k) => k < _s.Length ? _s[k] : null;

        public void Ws()
        {
            while (I < _s.Length && (_s[I] == ' ' || _s[I] == '\t' || _s[I] == '\r' || _s[I] == '\n')) I++;
        }

        public object Value()
        {
            if (I >= _s.Length) throw new JsonException("unexpected end");
            var c = _s[I];
            switch (c)
            {
                case '{': return Obj();
                case '[': return Arr();
                case '"': return Str();
                case 't': return Lit("true", true);
                case 'f': return Lit("false", false);
                case 'n': return Lit("null", JsonNull.Instance);
            }
            if (c == '-' || (c >= '0' && c <= '9')) return Num();
            throw new JsonException($"unexpected character at {I}");
        }

        private object Lit(string word, object v)
        {
            if (string.CompareOrdinal(_s, I, word, 0, word.Length) != 0) throw new JsonException($"bad literal at {I}");
            I += word.Length;
            return v;
        }

        private void Enter()
        {
            if (++_depth > MaxDepth) throw new JsonException("nesting too deep");
        }

        private Dictionary<string, object> Obj()
        {
            Enter();
            var o = new Dictionary<string, object>(StringComparer.Ordinal);
            I++;
            Ws();
            if (At(I) == '}') { I++; _depth--; return o; }
            while (true)
            {
                Ws();
                if (At(I) != '"') throw new JsonException($"expected key at {I}");
                var k = Str();
                Ws();
                if (At(I) != ':') throw new JsonException($"expected ':' at {I}");
                I++;
                Ws();
                o[k] = Value();
                Ws();
                var c = At(I);
                if (c == null) throw new JsonException("unexpected end");
                I++;
                if (c == ',') continue;
                if (c == '}') { _depth--; return o; }
                throw new JsonException($"expected ',' or '}}' at {I - 1}");
            }
        }

        private List<object> Arr()
        {
            Enter();
            var a = new List<object>();
            I++;
            Ws();
            if (At(I) == ']') { I++; _depth--; return a; }
            while (true)
            {
                Ws();
                a.Add(Value());
                Ws();
                var c = At(I);
                if (c == null) throw new JsonException("unexpected end");
                I++;
                if (c == ',') continue;
                if (c == ']') { _depth--; return a; }
                throw new JsonException($"expected ',' or ']' at {I - 1}");
            }
        }

        private int Hex4()
        {
            if (_s.Length - I < 4) return -1;
            var x = 0;
            for (var k = 0; k < 4; k++)
            {
                var d = HexValue(_s[I + k]);
                if (d < 0) return -1;
                x = x * 16 + d;
            }
            I += 4;
            return x;
        }

        private static int HexValue(char c) =>
            c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1;

        private string Str()
        {
            var b = new StringBuilder();
            I++;
            while (true)
            {
                if (I >= _s.Length) throw new JsonException("unterminated string");
                var c = _s[I++];
                if (c == '"') return b.ToString();
                if (c < ' ') throw new JsonException($"control character in string at {I - 1}");
                if (char.IsSurrogate(c))
                {
                    // Raw surrogates come from the UTF-16 string; they must form a pair.
                    if (char.IsHighSurrogate(c) && I < _s.Length && char.IsLowSurrogate(_s[I])) { b.Append(c).Append(_s[I++]); continue; }
                    throw new JsonException("lone surrogate in string");
                }
                if (c != '\\') { b.Append(c); continue; }
                if (I >= _s.Length) throw new JsonException("unterminated string");
                var e = _s[I++];
                switch (e)
                {
                    case '"': case '\\': case '/': b.Append(e); break;
                    case 'b': b.Append('\b'); break;
                    case 'f': b.Append('\f'); break;
                    case 'n': b.Append('\n'); break;
                    case 'r': b.Append('\r'); break;
                    case 't': b.Append('\t'); break;
                    case 'u':
                    {
                        var u = Hex4();
                        if (u < 0) throw new JsonException("\\u escape needs 4 hex digits");
                        if (u == 0) throw new JsonException("\\u0000 is not supported");
                        if (u >= 0xDC00 && u <= 0xDFFF) throw new JsonException("lone low surrogate");
                        if (u >= 0xD800 && u <= 0xDBFF)
                        {
                            if (_s.Length - I < 2 || _s[I] != '\\' || _s[I + 1] != 'u')
                                throw new JsonException("high surrogate without low surrogate");
                            I += 2;
                            var lo = Hex4();
                            if (lo < 0xDC00 || lo > 0xDFFF) throw new JsonException("high surrogate without low surrogate");
                            b.Append((char)u).Append((char)lo);
                        }
                        else b.Append((char)u);
                        break;
                    }
                    default: throw new JsonException("bad escape");
                }
            }
        }

        private bool Digits()
        {
            var start = I;
            while (I < _s.Length && _s[I] >= '0' && _s[I] <= '9') I++;
            return I > start;
        }

        private object Num()
        {
            var start = I;
            var isInt = true;
            if (_s[I] == '-') I++;
            if (I >= _s.Length) throw new JsonException("bad number");
            if (_s[I] == '0') I++;
            else if (!Digits()) throw new JsonException("bad number");
            if (At(I) == '.')
            {
                isInt = false;
                I++;
                if (!Digits()) throw new JsonException("bad number");
            }
            if (At(I) == 'e' || At(I) == 'E')
            {
                isInt = false;
                I++;
                if (At(I) == '+' || At(I) == '-') I++;
                if (!Digits()) throw new JsonException("bad number");
            }
            var t = _s.Substring(start, I - start);
            if (isInt && long.TryParse(t, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out var l)) return l;
            return double.Parse(t, NumberStyles.Float, CultureInfo.InvariantCulture);
        }
    }
}

/// <summary>Typed accessors used by the decoder (throw a readable error on a contract mismatch).</summary>
internal static class JsonAccess
{
    public static Dictionary<string, object>? Obj(this Dictionary<string, object> o, string k) =>
        o.TryGetValue(k, out var v) ? v as Dictionary<string, object> : null;
    public static string? Str(this Dictionary<string, object> o, string k) => o.TryGetValue(k, out var v) ? v as string : null;
    public static int? Int(this Dictionary<string, object> o, string k) =>
        o.TryGetValue(k, out var v) && v is long l && l >= int.MinValue && l <= int.MaxValue ? (int)l : null;
    public static bool? Bool(this Dictionary<string, object> o, string k) => o.TryGetValue(k, out var v) && v is bool b ? b : null;
    public static List<object>? List(this Dictionary<string, object> o, string k) => o.TryGetValue(k, out var v) ? v as List<object> : null;
    public static string Req(this Dictionary<string, object> o, string k) => o.Str(k) ?? throw new JsonException($"missing \"{k}\"");
}
