// Minimal test runner (no test framework package): every public static method marked [Test] in this assembly runs once.
// Exit code 0 = all passed, 1 = at least one failure, 2 = setup error. Never prints settings values or addresses.
using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using MetroPocket.Core;

namespace MetroPocket.Core.Tests;

[AttributeUsage(AttributeTargets.Method)]
public sealed class TestAttribute : Attribute { }

public sealed class AssertionFailed : Exception
{
    public AssertionFailed(string message) : base(message) { }
}

public static class A
{
    public static void Eq<T>(T expected, T actual, string what = "")
    {
        if (!EqualityComparer<T>.Default.Equals(expected, actual))
            throw new AssertionFailed($"{what} expected <{Show(expected)}> but was <{Show(actual)}>");
    }

    public static void SetEq<T>(IEnumerable<T> expected, IEnumerable<T> actual, string what = "")
    {
        var e = new HashSet<T>(expected);
        var a = new HashSet<T>(actual);
        if (!e.SetEquals(a))
            throw new AssertionFailed($"{what} sets differ: missing [{string.Join(", ", e.Except(a))}] extra [{string.Join(", ", a.Except(e))}]");
    }

    public static void True(bool cond, string what = "")
    {
        if (!cond) throw new AssertionFailed($"expected true: {what}");
    }

    public static void False(bool cond, string what = "") => True(!cond, "not " + what);

    public static void Null(object? v, string what = "")
    {
        if (v != null) throw new AssertionFailed($"expected null: {what} was <{Show(v)}>");
    }

    public static T NotNull<T>(T? v, string what = "") where T : class => v ?? throw new AssertionFailed($"expected non-null: {what}");

    public static TEx Throws<TEx>(Action a, string what = "") where TEx : Exception
    {
        try
        {
            a();
        }
        catch (TEx e)
        {
            return e;
        }
        catch (Exception e)
        {
            throw new AssertionFailed($"{what} expected {typeof(TEx).Name} but got {e.GetType().Name}: {e.Message}");
        }
        throw new AssertionFailed($"{what} expected {typeof(TEx).Name} but nothing was thrown");
    }

    private static string Show(object? o) => o switch
    {
        null => "null",
        string s => s,
        IEnumerable e => "[" + string.Join(", ", e.Cast<object?>().Select(Show)) + "]",
        _ => o.ToString() ?? "",
    };
}

/// <summary>Repository root and the shared/ readers (same relative layout as the files copied next to the app).</summary>
public static class Repo
{
    public static readonly string Root = FindRoot();

    private static string FindRoot()
    {
        var env = Environment.GetEnvironmentVariable("MP_REPO_ROOT");
        if (!string.IsNullOrEmpty(env)) return Path.GetFullPath(env);
        var meta = typeof(Repo).Assembly.GetCustomAttributes<AssemblyMetadataAttribute>().FirstOrDefault(m => m.Key == "MpRepoRoot");
        if (meta?.Value is { Length: > 0 } v) return v;
        throw new InvalidOperationException("repository root unknown (set MP_REPO_ROOT)");
    }

    public static string File(string rel) => Path.Combine(Root, rel.Replace('/', Path.DirectorySeparatorChar));
    public static string Text(string rel) => Json.ReadTextFile(File(rel));

    public static readonly ResourceReader Reader = path =>
    {
        string rel;
        if (path.StartsWith("fixtures/", StringComparison.Ordinal)) rel = "shared/test-fixtures/" + path.Substring("fixtures/".Length);
        else if (path == "translations/strings.json") rel = "shared/translations/strings.json";
        else if (path == "tokens/tokens.json") rel = "shared/design-tokens/tokens.json";
        else throw new ArgumentException($"unknown resource {path}");
        return Text(rel);
    };

    public static TransitScenario Fixture(string name) => MockTransitDataProvider.LoadFixture(Reader, name);

    private static IReadOnlyDictionary<AppLanguage, IReadOnlyDictionary<string, string>>? _tables;
    public static IReadOnlyDictionary<AppLanguage, IReadOnlyDictionary<string, string>> Tables =>
        _tables ??= L10n.Tables(Reader("translations/strings.json"));

    public static L10n L(AppLanguage lang) => new(lang, Tables[lang]);

    public static DateTimeOffset Paris(string iso) => ServiceTime.ParseIso(iso) ?? throw new ArgumentException(iso);
}

public static class Program
{
    public static int Main(string[] args)
    {
        Console.OutputEncoding = System.Text.Encoding.UTF8;
        Console.WriteLine($"env: os={RuntimeInformation.OSDescription.Trim()} arch={RuntimeInformation.ProcessArchitecture} " +
                          $"dotnet={RuntimeInformation.FrameworkDescription} localZone={TimeZoneInfo.Local.Id} paris={ServiceTime.ResolvedBy}");
        try
        {
            Console.WriteLine($"repo: shared/ found = {Directory.Exists(Repo.File("shared/test-fixtures"))}");
        }
        catch (Exception e)
        {
            Console.WriteLine($"ERROR: {e.Message}");
            return 2;
        }
        var filter = args.Length > 0 ? args[0] : null;
        var tests = typeof(Program).Assembly.GetTypes()
            .SelectMany(t => t.GetMethods(BindingFlags.Public | BindingFlags.Static))
            .Where(m => m.GetCustomAttribute<TestAttribute>() != null)
            .OrderBy(m => m.DeclaringType!.Name, StringComparer.Ordinal).ThenBy(m => m.Name, StringComparer.Ordinal)
            .Where(m => filter == null || $"{m.DeclaringType!.Name}.{m.Name}".Contains(filter, StringComparison.Ordinal))
            .ToList();
        var failed = 0;
        foreach (var m in tests)
        {
            var name = $"{m.DeclaringType!.Name}.{m.Name}";
            try
            {
                m.Invoke(null, null);
                Console.WriteLine($"PASS {name}");
            }
            catch (TargetInvocationException e) when (e.InnerException is SkipException s)
            {
                Console.WriteLine($"SKIP {name}: {s.Message}");
            }
            catch (TargetInvocationException e)
            {
                failed++;
                var inner = e.InnerException ?? e;
                Console.WriteLine($"FAIL {name}: {inner.GetType().Name}: {inner.Message}");
                if (inner is not AssertionFailed) Console.WriteLine(inner.StackTrace);
            }
        }
        Console.WriteLine($"RESULT: {tests.Count} tests, {tests.Count - failed} passed, {failed} failed");
        if (tests.Count == 0) return 2;
        return failed == 0 ? 0 : 1;
    }
}

public sealed class SkipException : Exception
{
    public SkipException(string message) : base(message) { }
}
