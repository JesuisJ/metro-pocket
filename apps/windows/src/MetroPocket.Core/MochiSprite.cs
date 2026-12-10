// Mochi v2 — original 16×14 pixel monster with transit props. Port of design/assets/mochi-v2.js (via the Kotlin
// `MochiSprite.kt`), checked cell by cell against the golden file shared with macOS / iOS / Android / Linux.
using System.Collections.Generic;
using System.Linq;

namespace MetroPocket.Core;

public enum Ink { Outline, Shade, Fill }

public readonly record struct Cell(int X, int Y, Ink Ink)
{
    public char InkChar => Ink switch { Ink.Outline => 'o', Ink.Shade => 's', _ => 'f' };
}

public static class MochiSprite
{
    /// <summary>SVG viewBox of the prototype: x −9…23, y −8…15.</summary>
    public const int VbMinX = -9, VbMinY = -8, VbWidth = 32, VbHeight = 23;

    private static readonly string[] Body =
    {
        ".....######.....", "...##......##...", "..#..........#..", ".#............#.", ".#............#.",
        "#..............#", "#..............#", "#..............#", "#..............#", "#..............#",
        ".#............#.", "..##........##..", "....########....",
    };

    private static (int, int)[] P(params int[] xy)
    {
        var o = new (int, int)[xy.Length / 2];
        for (var i = 0; i < o.Length; i++) o[i] = (xy[2 * i], xy[2 * i + 1]);
        return o;
    }

    private static readonly Dictionary<string, (int, int)[]> Ant = new()
    {
        ["up"] = P(9, -3, 10, -3, 8, -2, 9, -2, 8, -1),
        ["left"] = P(6, -3, 7, -3, 7, -2, 8, -2, 8, -1),
        ["droop"] = P(8, -1, 7, -2, 6, -2, 5, -1),
    };

    private static readonly Dictionary<string, (int, int)[]> Feet = new()
    {
        ["a"] = P(3, 13, 4, 13, 11, 13, 12, 13),
        ["b"] = P(2, 13, 3, 13, 12, 13, 13, 13),
        ["c"] = P(4, 13, 5, 13, 10, 13, 11, 13),
    };

    private static (int, int)[] Rect(int x0, int y0, int x1, int y1)
    {
        var o = new List<(int, int)>();
        for (var x = x0; x <= x1; x++)
            for (var y = y0; y <= y1; y++)
                if (x == x0 || x == x1 || y == y0 || y == y1) o.Add((x, y));
        return o.ToArray();
    }

    private static (int, int)[] FillR(int x0, int y0, int x1, int y1)
    {
        var o = new List<(int, int)>();
        for (var x = x0; x <= x1; x++)
            for (var y = y0; y <= y1; y++) o.Add((x, y));
        return o.ToArray();
    }

    private sealed record Prop((int, int)[] O, (int, int)[]? S = null, (int, int)[]? F = null);

    private static readonly (int, int)[] WatchRing = P(18, 1, 19, 1, 20, 1, 17, 2, 21, 2, 17, 3, 21, 3, 17, 4, 21, 4, 18, 5, 19, 5, 20, 5);

    private static readonly Dictionary<string, Prop> Props = new()
    {
        ["cup"] = new Prop(P(17, 7, 18, 7, 19, 7, 17, 8, 19, 8, 20, 8, 17, 9, 19, 9, 20, 9, 17, 10, 18, 10, 19, 10), S: P(18, 8, 18, 9)),
        ["steamA"] = new Prop(P(18, 5, 17, 4)),
        ["steamB"] = new Prop(P(18, 4, 19, 5)),
        ["card"] = new Prop(Rect(17, 0, 21, 3), S: P(18, 1, 19, 1, 20, 1), F: P(18, 2, 19, 2, 20, 2)),
        ["bag"] = new Prop(P(-4, 8, -3, 8).Concat(Rect(-5, 9, -2, 12)).ToArray(), S: P(-4, 10, -3, 10, -4, 11, -3, 11)),
        ["pack"] = new Prop(Rect(-4, 3, -1, 9), S: FillR(-3, 4, -2, 8)),
        ["speedA"] = new Prop(P(-8, 5, -7, 5, -8, 9, -7, 9)),
        ["speedB"] = new Prop(P(-8, 7, -7, 7, -6, 7)),
        ["sweat"] = new Prop(P(16, -1, 15, 0, 16, 0)),
        ["watchA"] = new Prop(WatchRing.Concat(P(19, 2, 19, 3, 20, 3)).ToArray()),
        ["watchB"] = new Prop(WatchRing.Concat(P(19, 2, 19, 3, 19, 4)).ToArray()),
        ["bang"] = new Prop(P(1, -6, 1, -5, 1, -4, 1, -2)),
        ["tearA"] = new Prop(P(4, 6)),
        ["tearB"] = new Prop(P(4, 7, 11, 6)),
        ["dropCard"] = new Prop(P(15, 12, 16, 12, 17, 12, 18, 12, 19, 12, 15, 13, 19, 13), S: P(16, 13, 17, 13, 18, 13)),
        ["dots2"] = new Prop(P(13, -4, 15, -4)),
        ["dots3"] = new Prop(P(13, -4, 15, -4, 17, -4)),
    };

    private static class Face
    {
        public static readonly (int, int)[] Relax = P(4, 5, 5, 5, 10, 5, 11, 5);
        public static readonly (int, int)[] Big = P(4, 4, 5, 4, 4, 5, 5, 5, 10, 4, 11, 4, 10, 5, 11, 5);
        public static readonly (int, int)[] Squint = P(4, 4, 5, 5, 4, 6, 11, 4, 10, 5, 11, 6);
        public static readonly (int, int)[] WorriedR = P(6, 4, 6, 5, 11, 4, 11, 5, 4, 3, 5, 2, 10, 3, 11, 2);
        public static readonly (int, int)[] Sad = P(4, 5, 5, 5, 10, 5, 11, 5, 5, 3, 10, 3);
        public static readonly (int, int)[] Up = P(5, 4, 10, 4);
        public static readonly (int, int)[] Smile = P(6, 7, 9, 7, 7, 8, 8, 8);
        public static readonly (int, int)[] Flat = P(7, 7, 8, 7);
        public static readonly (int, int)[] OpenM = P(7, 7, 8, 7, 7, 8, 8, 8);
        public static readonly (int, int)[] Wavy = P(6, 8, 7, 7, 8, 8, 9, 7);
        public static readonly (int, int)[] Frown = P(7, 7, 8, 7, 6, 8, 9, 8);
        public static readonly (int, int)[] Dot = P(7, 7);
    }

    private static readonly Dictionary<string, (int, int)[]> Arms = new()
    {
        ["down"] = P(-1, 7, 16, 7),
        ["cup"] = P(-1, 7, 16, 8),
        ["card"] = P(-1, 7, 16, 5, 17, 4),
        ["packA"] = P(16, 6),
        ["packB"] = P(16, 8),
        ["watch"] = P(-1, 7, 16, 6),
    };

    private sealed record Spec((int, int)[] E, (int, int)[] M, string[] Props, string Ft, string A, int Dy, string Arm, bool NoCheek = false);

    private static Spec[] SpecOf(MochiState s) => s switch
    {
        MochiState.IDLE => new[]
        {
            new Spec(Face.Relax, Face.Smile, new[] { "cup", "steamA" }, "a", "up", 0, "cup"),
            new Spec(Face.Relax, Face.Smile, new[] { "cup", "steamB" }, "a", "up", 1, "cup"),
        },
        MochiState.READY => new[]
        {
            new Spec(Face.Big, Face.Smile, new[] { "card", "bag" }, "a", "up", 0, "card"),
            new Spec(Face.Big, Face.Flat, new[] { "card", "bag" }, "a", "up", -1, "card"),
        },
        MochiState.RUN => new[]
        {
            new Spec(Face.Squint, Face.OpenM, new[] { "pack", "speedA", "sweat" }, "b", "left", 0, "packA"),
            new Spec(Face.Squint, Face.OpenM, new[] { "pack", "speedB" }, "c", "up", -1, "packB"),
        },
        MochiState.DEADLINE_PASSED => new[]
        {
            new Spec(Face.WorriedR, Face.Wavy, new[] { "watchA", "bang" }, "a", "up", 0, "watch"),
            new Spec(Face.WorriedR, Face.Wavy, new[] { "watchB" }, "a", "up", 0, "watch"),
        },
        MochiState.MISSED => new[]
        {
            new Spec(Face.Sad, Face.Frown, new[] { "tearA", "dropCard" }, "a", "droop", 1, "down"),
            new Spec(Face.Sad, Face.Frown, new[] { "tearB", "dropCard" }, "a", "droop", 1, "down"),
        },
        _ => new[]
        {
            new Spec(Face.Up, Face.Dot, new[] { "dots2" }, "a", "up", 0, "down", NoCheek: true),
            new Spec(Face.Up, Face.Dot, new[] { "dots3" }, "a", "left", 0, "down", NoCheek: true),
        },
    };

    /// <summary>Same painter's order as the JS: body → belly → cheeks → props (f, s, o) → antenna, feet, arms, eyes, mouth.</summary>
    private static IReadOnlyList<Cell> Build(Spec f)
    {
        var cells = new Dictionary<(int, int), Cell>();
        var order = new List<(int, int)>();
        void Put(int x, int y, Ink ink)
        {
            var k = (x, y + f.Dy);
            if (!cells.ContainsKey(k)) order.Add(k);
            cells[k] = new Cell(x, y + f.Dy, ink);
        }
        for (var y = 0; y < Body.Length; y++)
        {
            var row = Body[y];
            var a = row.IndexOf('#');
            var b = row.LastIndexOf('#');
            if (a >= 0) for (var x = a; x <= b; x++) Put(x, y, row[x] == '#' ? Ink.Outline : Ink.Fill);
        }
        foreach (var (x, y) in FillR(6, 10, 9, 11)) Put(x, y, Ink.Shade);
        if (!f.NoCheek) { Put(3, 6, Ink.Shade); Put(12, 6, Ink.Shade); }
        foreach (var k in f.Props)
        {
            var pr = Props[k];
            foreach (var (x, y) in pr.F ?? System.Array.Empty<(int, int)>()) Put(x, y, Ink.Fill);
            foreach (var (x, y) in pr.S ?? System.Array.Empty<(int, int)>()) Put(x, y, Ink.Shade);
            foreach (var (x, y) in pr.O) Put(x, y, Ink.Outline);
        }
        foreach (var (x, y) in Ant[f.A].Concat(Feet[f.Ft]).Concat(Arms[f.Arm]).Concat(f.E).Concat(f.M)) Put(x, y, Ink.Outline);
        return order.Select(k => cells[k]).ToList();
    }

    private static readonly Dictionary<MochiState, IReadOnlyList<IReadOnlyList<Cell>>> Cache =
        MochiStates.All.ToDictionary(s => s, s => (IReadOnlyList<IReadOnlyList<Cell>>)SpecOf(s).Select(Build).ToList());

    /// <summary>The two animation frames of a state.</summary>
    public static IReadOnlyList<IReadOnlyList<Cell>> Frames(MochiState s) => Cache[s];
}

/// <summary>7×7 pixel icons from the prototype.</summary>
public static class PixelIcons
{
    public static readonly IReadOnlyDictionary<string, string[]> Grids = new Dictionary<string, string[]>
    {
        ["home"] = new[] { "...#...", "..###..", ".#####.", "#######", ".#...#.", ".#.#.#.", ".#####." },
        ["route"] = new[] { "##.....", "##.....", ".#.....", ".####..", "....#..", "....##.", "....##." },
        ["settings"] = new[] { ".#.#.#.", "#######", ".##.##.", "###.###", ".##.##.", "#######", ".#.#.#." },
        ["pin"] = new[] { ".###...", "#...#..", "#.#.#..", "#...#..", ".#.#...", "..#....", "......." },
        ["walk"] = new[] { "...##..", "...##..", "..###..", ".#.##..", "...#.#.", "..#..#.", ".#...#." },
        ["metro"] = new[] { ".#####.", "#.....#", "#.#.#.#", "#.....#", "#######", ".#...#.", "#.....#" },
        ["rer"] = new[] { "#######", "#.#.#.#", "#######", "#.#.#.#", "#######", ".#...#.", "#.....#" },
        ["transfer"] = new[] { "..#....", ".######", "..#....", ".......", "....#..", "######.", "....#.." },
        ["station"] = new[] { ".#####.", "#######", "##...##", "##...##", "##...##", "#######", ".#####." },
        ["mini"] = new[] { "#######", "#.....#", "#.###.#", "#.###.#", "#.....#", "#######", "......." },
    };

    public static IReadOnlyList<Cell> Cells(string name)
    {
        var o = new List<Cell>();
        if (Grids.TryGetValue(name, out var g))
            for (var y = 0; y < g.Length; y++)
                for (var x = 0; x < g[y].Length; x++)
                    if (g[y][x] == '#') o.Add(new Cell(x, y, Ink.Outline));
        return o;
    }
}

/// <summary>Concept D tokens (docs/DESIGN.md, shared/design-tokens/tokens.json); a unit test checks they match the JSON.</summary>
public static class DesignTokens
{
    public static readonly IReadOnlyDictionary<string, uint> Colors = new Dictionary<string, uint>
    {
        ["shell"] = 0xE5E3D7, ["shellDark"] = 0xC9C6B4, ["shellInk"] = 0x5E5B4C, ["lcd"] = 0xB8C79B,
        ["lcdSecondary"] = 0x879E72, ["lcdHighlight"] = 0xCBD8AF, ["pixelSecondary"] = 0x526B43,
        ["pixelPrimary"] = 0x293C27, ["paper"] = 0xF4F2E8, ["alert"] = 0x8A3B2E,
    };

    public static readonly IReadOnlyDictionary<string, int> Radius = new Dictionary<string, int>
    {
        ["card"] = 16, ["device"] = 22, ["bezel"] = 14, ["lcd"] = 6, ["button"] = 12, ["chip"] = 6,
    };

    public const int MinTarget = 44;
    public const int BottomTabHeight = 56;

    public static readonly IReadOnlyDictionary<string, int> Type = new Dictionary<string, int>
    {
        ["logo"] = 20, ["bubble"] = 16, ["cardTitle"] = 17, ["countdownMobile"] = 40, ["countdownDesktop"] = 60,
        ["countdownCompact"] = 36, ["clock"] = 11, ["label"] = 12, ["body"] = 14, ["bodyLarge"] = 16,
    };
}
