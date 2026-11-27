import MetroPocketCore

/// Mochi v2 — original 16×14 pixel monster with transit props.
/// Exact port of `design/assets/mochi-v2.js` (verified cell-by-cell by MochiSpriteTests).
public enum MochiSprite {
    public enum Ink: Character, Sendable { case outline = "o", shade = "s", fill = "f" }
    public struct Cell: Hashable, Sendable {
        public let x: Int, y: Int, ink: Ink
    }
    /// SVG viewBox of the prototype: x −9…23, y −8…15.
    public static let viewBox = (minX: -9, minY: -8, width: 32, height: 23)

    typealias P = [(Int, Int)]
    static let body = [".....######.....", "...##......##...", "..#..........#..", ".#............#.", ".#............#.",
                       "#..............#", "#..............#", "#..............#", "#..............#", "#..............#",
                       ".#............#.", "..##........##..", "....########...."]
    static let ant: [String: P] = [
        "up": [(9, -3), (10, -3), (8, -2), (9, -2), (8, -1)],
        "left": [(6, -3), (7, -3), (7, -2), (8, -2), (8, -1)],
        "droop": [(8, -1), (7, -2), (6, -2), (5, -1)],
    ]
    static let feet: [String: P] = [
        "a": [(3, 13), (4, 13), (11, 13), (12, 13)],
        "b": [(2, 13), (3, 13), (12, 13), (13, 13)],
        "c": [(4, 13), (5, 13), (10, 13), (11, 13)],
    ]
    static func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> P {
        var o: P = []
        for x in x0...x1 { for y in y0...y1 where x == x0 || x == x1 || y == y0 || y == y1 { o.append((x, y)) } }
        return o
    }
    static func fillR(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> P {
        var o: P = []
        for x in x0...x1 { for y in y0...y1 { o.append((x, y)) } }
        return o
    }
    struct Prop { var o: P; var s: P = []; var f: P = [] }
    static let props: [String: Prop] = [
        "cup": Prop(o: [(17, 7), (18, 7), (19, 7), (17, 8), (19, 8), (20, 8), (17, 9), (19, 9), (20, 9), (17, 10), (18, 10), (19, 10)], s: [(18, 8), (18, 9)]),
        "steamA": Prop(o: [(18, 5), (17, 4)]), "steamB": Prop(o: [(18, 4), (19, 5)]),
        "card": Prop(o: rect(17, 0, 21, 3), s: [(18, 1), (19, 1), (20, 1)], f: [(18, 2), (19, 2), (20, 2)]),
        "bag": Prop(o: [(-4, 8), (-3, 8)] + rect(-5, 9, -2, 12), s: [(-4, 10), (-3, 10), (-4, 11), (-3, 11)]),
        "pack": Prop(o: rect(-4, 3, -1, 9), s: fillR(-3, 4, -2, 8)),
        "speedA": Prop(o: [(-8, 5), (-7, 5), (-8, 9), (-7, 9)]), "speedB": Prop(o: [(-8, 7), (-7, 7), (-6, 7)]),
        "sweat": Prop(o: [(16, -1), (15, 0), (16, 0)]),
        "watchA": Prop(o: [(18, 1), (19, 1), (20, 1), (17, 2), (21, 2), (17, 3), (21, 3), (17, 4), (21, 4), (18, 5), (19, 5), (20, 5), (19, 2), (19, 3), (20, 3)]),
        "watchB": Prop(o: [(18, 1), (19, 1), (20, 1), (17, 2), (21, 2), (17, 3), (21, 3), (17, 4), (21, 4), (18, 5), (19, 5), (20, 5), (19, 2), (19, 3), (19, 4)]),
        "bang": Prop(o: [(1, -6), (1, -5), (1, -4), (1, -2)]),
        "tearA": Prop(o: [(4, 6)]), "tearB": Prop(o: [(4, 7), (11, 6)]),
        "dropCard": Prop(o: [(15, 12), (16, 12), (17, 12), (18, 12), (19, 12), (15, 13), (19, 13)], s: [(16, 13), (17, 13), (18, 13)]),
        "dots2": Prop(o: [(13, -4), (15, -4)]), "dots3": Prop(o: [(13, -4), (15, -4), (17, -4)]),
    ]
    enum Face {
        static let relax: P = [(4, 5), (5, 5), (10, 5), (11, 5)]
        static let big: P = [(4, 4), (5, 4), (4, 5), (5, 5), (10, 4), (11, 4), (10, 5), (11, 5)]
        static let squint: P = [(4, 4), (5, 5), (4, 6), (11, 4), (10, 5), (11, 6)]
        static let worriedR: P = [(6, 4), (6, 5), (11, 4), (11, 5), (4, 3), (5, 2), (10, 3), (11, 2)]
        static let sad: P = [(4, 5), (5, 5), (10, 5), (11, 5), (5, 3), (10, 3)]
        static let up: P = [(5, 4), (10, 4)]
        static let smile: P = [(6, 7), (9, 7), (7, 8), (8, 8)]
        static let flat: P = [(7, 7), (8, 7)]
        static let openM: P = [(7, 7), (8, 7), (7, 8), (8, 8)]
        static let wavy: P = [(6, 8), (7, 7), (8, 8), (9, 7)]
        static let frown: P = [(7, 7), (8, 7), (6, 8), (9, 8)]
        static let dot: P = [(7, 7)]
    }
    static let arms: [String: P] = [
        "down": [(-1, 7), (16, 7)], "cup": [(-1, 7), (16, 8)], "card": [(-1, 7), (16, 5), (17, 4)],
        "packA": [(16, 6)], "packB": [(16, 8)], "watch": [(-1, 7), (16, 6)],
    ]
    struct FrameSpec { var e: P; var m: P; var p: [String]; var ft: String; var a: String; var dy: Int; var arm: String; var noCheek = false }

    static func spec(_ s: MochiState) -> [FrameSpec] {
        switch s {
        case .idle: return [
            FrameSpec(e: Face.relax, m: Face.smile, p: ["cup", "steamA"], ft: "a", a: "up", dy: 0, arm: "cup"),
            FrameSpec(e: Face.relax, m: Face.smile, p: ["cup", "steamB"], ft: "a", a: "up", dy: 1, arm: "cup")]
        case .ready: return [
            FrameSpec(e: Face.big, m: Face.smile, p: ["card", "bag"], ft: "a", a: "up", dy: 0, arm: "card"),
            FrameSpec(e: Face.big, m: Face.flat, p: ["card", "bag"], ft: "a", a: "up", dy: -1, arm: "card")]
        case .run: return [
            FrameSpec(e: Face.squint, m: Face.openM, p: ["pack", "speedA", "sweat"], ft: "b", a: "left", dy: 0, arm: "packA"),
            FrameSpec(e: Face.squint, m: Face.openM, p: ["pack", "speedB"], ft: "c", a: "up", dy: -1, arm: "packB")]
        case .deadlinePassed: return [
            FrameSpec(e: Face.worriedR, m: Face.wavy, p: ["watchA", "bang"], ft: "a", a: "up", dy: 0, arm: "watch"),
            FrameSpec(e: Face.worriedR, m: Face.wavy, p: ["watchB"], ft: "a", a: "up", dy: 0, arm: "watch")]
        case .missed: return [
            FrameSpec(e: Face.sad, m: Face.frown, p: ["tearA", "dropCard"], ft: "a", a: "droop", dy: 1, arm: "down"),
            FrameSpec(e: Face.sad, m: Face.frown, p: ["tearB", "dropCard"], ft: "a", a: "droop", dy: 1, arm: "down")]
        case .unknown: return [
            FrameSpec(e: Face.up, m: Face.dot, p: ["dots2"], ft: "a", a: "up", dy: 0, arm: "down", noCheek: true),
            FrameSpec(e: Face.up, m: Face.dot, p: ["dots3"], ft: "a", a: "left", dy: 0, arm: "down", noCheek: true)]
        }
    }

    /// Same painter's order as the JS: body → belly → cheeks → props (f, s, o) → antenna, feet, arms, eyes, mouth.
    static func build(_ f: FrameSpec) -> [Cell] {
        var cells: [String: Cell] = [:]
        var order: [String] = []
        func put(_ x: Int, _ y: Int, _ ink: Ink) {
            let k = "\(x),\(y + f.dy)"
            if cells[k] == nil { order.append(k) }
            cells[k] = Cell(x: x, y: y + f.dy, ink: ink)
        }
        for (y, row) in body.enumerated() {
            let chars = Array(row)
            guard let a = chars.firstIndex(of: "#"), let b = chars.lastIndex(of: "#") else { continue }
            for x in a...b { put(x, y, chars[x] == "#" ? .outline : .fill) }
        }
        for (x, y) in fillR(6, 10, 9, 11) { put(x, y, .shade) }
        if !f.noCheek { put(3, 6, .shade); put(12, 6, .shade) }
        for k in f.p {
            let pr = props[k]!
            for (x, y) in pr.f { put(x, y, .fill) }
            for (x, y) in pr.s { put(x, y, .shade) }
            for (x, y) in pr.o { put(x, y, .outline) }
        }
        for (x, y) in ant[f.a]! + feet[f.ft]! + arms[f.arm]! + f.e + f.m { put(x, y, .outline) }
        return order.map { cells[$0]! }
    }

    private static let cache: [MochiState: [[Cell]]] = {
        var c: [MochiState: [[Cell]]] = [:]
        for s in MochiState.allCases { c[s] = spec(s).map(build) }
        return c
    }()

    /// The two animation frames of a state.
    public static func frames(_ s: MochiState) -> [[Cell]] { cache[s]! }
}

/// 7×7 pixel icons from the prototype.
public enum PixelIcons {
    public static let grids: [String: [String]] = [
        "home": ["...#...", "..###..", ".#####.", "#######", ".#...#.", ".#.#.#.", ".#####."],
        "route": ["##.....", "##.....", ".#.....", ".####..", "....#..", "....##.", "....##."],
        "settings": [".#.#.#.", "#######", ".##.##.", "###.###", ".##.##.", "#######", ".#.#.#."],
        "pin": [".###...", "#...#..", "#.#.#..", "#...#..", ".#.#...", "..#....", "......."],
        "walk": ["...##..", "...##..", "..###..", ".#.##..", "...#.#.", "..#..#.", ".#...#."],
        "metro": [".#####.", "#.....#", "#.#.#.#", "#.....#", "#######", ".#...#.", "#.....#"],
        "rer": ["#######", "#.#.#.#", "#######", "#.#.#.#", "#######", ".#...#.", "#.....#"],
        "transfer": ["..#....", ".######", "..#....", ".......", "....#..", "######.", "....#.."],
        "station": [".#####.", "#######", "##...##", "##...##", "##...##", "#######", ".#####."],
        "mini": ["#######", "#.....#", "#.###.#", "#.###.#", "#.....#", "#######", "......."],
    ]
}
