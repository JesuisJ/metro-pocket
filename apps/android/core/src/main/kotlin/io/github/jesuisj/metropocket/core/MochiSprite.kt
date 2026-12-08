package io.github.jesuisj.metropocket.core

/**
 * Mochi v2 — original 16×14 pixel monster with transit props.
 * Port of design/assets/mochi-v2.js (and of the Swift `MochiSprite`), verified cell by cell
 * against the same golden file as macOS / iOS (apps/macos/Tests/MetroPocketUITests/Golden/mochi-v2-cells.json).
 */
object MochiSprite {
    enum class Ink(val raw: Char) { OUTLINE('o'), SHADE('s'), FILL('f') }
    data class Cell(val x: Int, val y: Int, val ink: Ink)

    /** SVG viewBox of the prototype: x −9…23, y −8…15. */
    const val VB_MIN_X = -9
    const val VB_MIN_Y = -8
    const val VB_WIDTH = 32
    const val VB_HEIGHT = 23

    private typealias P = List<Pair<Int, Int>>

    private val body = listOf(
        ".....######.....", "...##......##...", "..#..........#..", ".#............#.", ".#............#.",
        "#..............#", "#..............#", "#..............#", "#..............#", "#..............#",
        ".#............#.", "..##........##..", "....########....",
    )
    private val ant: Map<String, P> = mapOf(
        "up" to listOf(9 to -3, 10 to -3, 8 to -2, 9 to -2, 8 to -1),
        "left" to listOf(6 to -3, 7 to -3, 7 to -2, 8 to -2, 8 to -1),
        "droop" to listOf(8 to -1, 7 to -2, 6 to -2, 5 to -1),
    )
    private val feet: Map<String, P> = mapOf(
        "a" to listOf(3 to 13, 4 to 13, 11 to 13, 12 to 13),
        "b" to listOf(2 to 13, 3 to 13, 12 to 13, 13 to 13),
        "c" to listOf(4 to 13, 5 to 13, 10 to 13, 11 to 13),
    )

    private fun rect(x0: Int, y0: Int, x1: Int, y1: Int): P {
        val o = ArrayList<Pair<Int, Int>>()
        for (x in x0..x1) for (y in y0..y1) if (x == x0 || x == x1 || y == y0 || y == y1) o.add(x to y)
        return o
    }

    private fun fillR(x0: Int, y0: Int, x1: Int, y1: Int): P {
        val o = ArrayList<Pair<Int, Int>>()
        for (x in x0..x1) for (y in y0..y1) o.add(x to y)
        return o
    }

    private class Prop(val o: P, val s: P = emptyList(), val f: P = emptyList())

    private val watchRing = listOf(18 to 1, 19 to 1, 20 to 1, 17 to 2, 21 to 2, 17 to 3, 21 to 3, 17 to 4, 21 to 4, 18 to 5, 19 to 5, 20 to 5)
    private val props: Map<String, Prop> = mapOf(
        "cup" to Prop(
            listOf(17 to 7, 18 to 7, 19 to 7, 17 to 8, 19 to 8, 20 to 8, 17 to 9, 19 to 9, 20 to 9, 17 to 10, 18 to 10, 19 to 10),
            s = listOf(18 to 8, 18 to 9),
        ),
        "steamA" to Prop(listOf(18 to 5, 17 to 4)), "steamB" to Prop(listOf(18 to 4, 19 to 5)),
        "card" to Prop(rect(17, 0, 21, 3), s = listOf(18 to 1, 19 to 1, 20 to 1), f = listOf(18 to 2, 19 to 2, 20 to 2)),
        "bag" to Prop(listOf(-4 to 8, -3 to 8) + rect(-5, 9, -2, 12), s = listOf(-4 to 10, -3 to 10, -4 to 11, -3 to 11)),
        "pack" to Prop(rect(-4, 3, -1, 9), s = fillR(-3, 4, -2, 8)),
        "speedA" to Prop(listOf(-8 to 5, -7 to 5, -8 to 9, -7 to 9)), "speedB" to Prop(listOf(-8 to 7, -7 to 7, -6 to 7)),
        "sweat" to Prop(listOf(16 to -1, 15 to 0, 16 to 0)),
        "watchA" to Prop(watchRing + listOf(19 to 2, 19 to 3, 20 to 3)),
        "watchB" to Prop(watchRing + listOf(19 to 2, 19 to 3, 19 to 4)),
        "bang" to Prop(listOf(1 to -6, 1 to -5, 1 to -4, 1 to -2)),
        "tearA" to Prop(listOf(4 to 6)), "tearB" to Prop(listOf(4 to 7, 11 to 6)),
        "dropCard" to Prop(listOf(15 to 12, 16 to 12, 17 to 12, 18 to 12, 19 to 12, 15 to 13, 19 to 13), s = listOf(16 to 13, 17 to 13, 18 to 13)),
        "dots2" to Prop(listOf(13 to -4, 15 to -4)), "dots3" to Prop(listOf(13 to -4, 15 to -4, 17 to -4)),
    )

    private object Face {
        val relax = listOf(4 to 5, 5 to 5, 10 to 5, 11 to 5)
        val big = listOf(4 to 4, 5 to 4, 4 to 5, 5 to 5, 10 to 4, 11 to 4, 10 to 5, 11 to 5)
        val squint = listOf(4 to 4, 5 to 5, 4 to 6, 11 to 4, 10 to 5, 11 to 6)
        val worriedR = listOf(6 to 4, 6 to 5, 11 to 4, 11 to 5, 4 to 3, 5 to 2, 10 to 3, 11 to 2)
        val sad = listOf(4 to 5, 5 to 5, 10 to 5, 11 to 5, 5 to 3, 10 to 3)
        val up = listOf(5 to 4, 10 to 4)
        val smile = listOf(6 to 7, 9 to 7, 7 to 8, 8 to 8)
        val flat = listOf(7 to 7, 8 to 7)
        val openM = listOf(7 to 7, 8 to 7, 7 to 8, 8 to 8)
        val wavy = listOf(6 to 8, 7 to 7, 8 to 8, 9 to 7)
        val frown = listOf(7 to 7, 8 to 7, 6 to 8, 9 to 8)
        val dot = listOf(7 to 7)
    }

    private val arms: Map<String, P> = mapOf(
        "down" to listOf(-1 to 7, 16 to 7), "cup" to listOf(-1 to 7, 16 to 8), "card" to listOf(-1 to 7, 16 to 5, 17 to 4),
        "packA" to listOf(16 to 6), "packB" to listOf(16 to 8), "watch" to listOf(-1 to 7, 16 to 6),
    )

    private class Spec(
        val e: P, val m: P, val p: List<String>, val ft: String, val a: String, val dy: Int, val arm: String,
        val noCheek: Boolean = false,
    )

    private fun spec(s: MochiState): List<Spec> = when (s) {
        MochiState.IDLE -> listOf(
            Spec(Face.relax, Face.smile, listOf("cup", "steamA"), "a", "up", 0, "cup"),
            Spec(Face.relax, Face.smile, listOf("cup", "steamB"), "a", "up", 1, "cup"),
        )
        MochiState.READY -> listOf(
            Spec(Face.big, Face.smile, listOf("card", "bag"), "a", "up", 0, "card"),
            Spec(Face.big, Face.flat, listOf("card", "bag"), "a", "up", -1, "card"),
        )
        MochiState.RUN -> listOf(
            Spec(Face.squint, Face.openM, listOf("pack", "speedA", "sweat"), "b", "left", 0, "packA"),
            Spec(Face.squint, Face.openM, listOf("pack", "speedB"), "c", "up", -1, "packB"),
        )
        MochiState.DEADLINE_PASSED -> listOf(
            Spec(Face.worriedR, Face.wavy, listOf("watchA", "bang"), "a", "up", 0, "watch"),
            Spec(Face.worriedR, Face.wavy, listOf("watchB"), "a", "up", 0, "watch"),
        )
        MochiState.MISSED -> listOf(
            Spec(Face.sad, Face.frown, listOf("tearA", "dropCard"), "a", "droop", 1, "down"),
            Spec(Face.sad, Face.frown, listOf("tearB", "dropCard"), "a", "droop", 1, "down"),
        )
        MochiState.UNKNOWN -> listOf(
            Spec(Face.up, Face.dot, listOf("dots2"), "a", "up", 0, "down", noCheek = true),
            Spec(Face.up, Face.dot, listOf("dots3"), "a", "left", 0, "down", noCheek = true),
        )
    }

    /** Same painter's order as the JS: body → belly → cheeks → props (f, s, o) → antenna, feet, arms, eyes, mouth. */
    private fun build(f: Spec): List<Cell> {
        val cells = LinkedHashMap<Pair<Int, Int>, Cell>()
        fun put(x: Int, y: Int, ink: Ink) {
            cells[x to (y + f.dy)] = Cell(x, y + f.dy, ink)
        }
        body.forEachIndexed { y, row ->
            val a = row.indexOf('#')
            val b = row.lastIndexOf('#')
            if (a >= 0) for (x in a..b) put(x, y, if (row[x] == '#') Ink.OUTLINE else Ink.FILL)
        }
        for ((x, y) in fillR(6, 10, 9, 11)) put(x, y, Ink.SHADE)
        if (!f.noCheek) { put(3, 6, Ink.SHADE); put(12, 6, Ink.SHADE) }
        for (k in f.p) {
            val pr = props.getValue(k)
            for ((x, y) in pr.f) put(x, y, Ink.FILL)
            for ((x, y) in pr.s) put(x, y, Ink.SHADE)
            for ((x, y) in pr.o) put(x, y, Ink.OUTLINE)
        }
        for ((x, y) in ant.getValue(f.a) + feet.getValue(f.ft) + arms.getValue(f.arm) + f.e + f.m) put(x, y, Ink.OUTLINE)
        return cells.values.toList()
    }

    private val cache: Map<MochiState, List<List<Cell>>> = MochiState.entries.associateWith { s -> spec(s).map(::build) }

    /** The two animation frames of a state. */
    fun frames(s: MochiState): List<List<Cell>> = cache.getValue(s)
}

/** 7×7 pixel icons from the prototype. */
object PixelIcons {
    val grids: Map<String, List<String>> = mapOf(
        "home" to listOf("...#...", "..###..", ".#####.", "#######", ".#...#.", ".#.#.#.", ".#####."),
        "route" to listOf("##.....", "##.....", ".#.....", ".####..", "....#..", "....##.", "....##."),
        "settings" to listOf(".#.#.#.", "#######", ".##.##.", "###.###", ".##.##.", "#######", ".#.#.#."),
        "pin" to listOf(".###...", "#...#..", "#.#.#..", "#...#..", ".#.#...", "..#....", "......."),
        "walk" to listOf("...##..", "...##..", "..###..", ".#.##..", "...#.#.", "..#..#.", ".#...#."),
        "metro" to listOf(".#####.", "#.....#", "#.#.#.#", "#.....#", "#######", ".#...#.", "#.....#"),
        "rer" to listOf("#######", "#.#.#.#", "#######", "#.#.#.#", "#######", ".#...#.", "#.....#"),
        "transfer" to listOf("..#....", ".######", "..#....", ".......", "....#..", "######.", "....#.."),
        "station" to listOf(".#####.", "#######", "##...##", "##...##", "##...##", "#######", ".#####."),
        "mini" to listOf("#######", "#.....#", "#.###.#", "#.###.#", "#.....#", "#######", "......."),
    )

    fun cells(name: String): List<MochiSprite.Cell> {
        val out = ArrayList<MochiSprite.Cell>()
        grids[name]?.forEachIndexed { y, row ->
            row.forEachIndexed { x, ch -> if (ch == '#') out.add(MochiSprite.Cell(x, y, MochiSprite.Ink.OUTLINE)) }
        }
        return out
    }
}

/** Concept D tokens (docs/DESIGN.md, shared/design-tokens/tokens.json); a unit test checks they match the JSON. */
object DesignTokens {
    val colors: Map<String, Long> = linkedMapOf(
        "shell" to 0xE5E3D7, "shellDark" to 0xC9C6B4, "shellInk" to 0x5E5B4C, "lcd" to 0xB8C79B,
        "lcdSecondary" to 0x879E72, "lcdHighlight" to 0xCBD8AF, "pixelSecondary" to 0x526B43,
        "pixelPrimary" to 0x293C27, "paper" to 0xF4F2E8, "alert" to 0x8A3B2E,
    )
    val radius = mapOf("card" to 16, "device" to 22, "bezel" to 14, "lcd" to 6, "button" to 12, "chip" to 6)
    const val MIN_TARGET = 44
    const val BOTTOM_TAB_HEIGHT = 56
    val type = mapOf(
        "logo" to 20, "bubble" to 16, "cardTitle" to 17, "countdownMobile" to 40, "countdownDesktop" to 60,
        "countdownCompact" to 36, "clock" to 11, "label" to 12, "body" to 14, "bodyLarge" to 16,
    )
}
