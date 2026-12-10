/*
 * Mochi v2 — original 16×14 pixel monster with transit props (port of design/assets/mochi-v2.js via the Kotlin
 * MochiSprite), checked cell by cell against the golden file shared with macOS / iOS / Android.
 * Plus the 7×7 pixel icons and the Concept D design tokens.
 */
#include "mp_core.h"

#include <string.h>

typedef struct { int x, y; } P;
#define END { 99, 99 }
#define IS_END(p) ((p).x == 99)
#define MAXP 64

static const char *const BODY[] = {
    ".....######.....", "...##......##...", "..#..........#..", ".#............#.", ".#............#.",
    "#..............#", "#..............#", "#..............#", "#..............#", "#..............#",
    ".#............#.", "..##........##..", "....########....",
};

static const P ANT_UP[] = { { 9, -3 }, { 10, -3 }, { 8, -2 }, { 9, -2 }, { 8, -1 }, END };
static const P ANT_LEFT[] = { { 6, -3 }, { 7, -3 }, { 7, -2 }, { 8, -2 }, { 8, -1 }, END };
static const P ANT_DROOP[] = { { 8, -1 }, { 7, -2 }, { 6, -2 }, { 5, -1 }, END };
static const P FEET_A[] = { { 3, 13 }, { 4, 13 }, { 11, 13 }, { 12, 13 }, END };
static const P FEET_B[] = { { 2, 13 }, { 3, 13 }, { 12, 13 }, { 13, 13 }, END };
static const P FEET_C[] = { { 4, 13 }, { 5, 13 }, { 10, 13 }, { 11, 13 }, END };

static const P F_RELAX[] = { { 4, 5 }, { 5, 5 }, { 10, 5 }, { 11, 5 }, END };
static const P F_BIG[] = { { 4, 4 }, { 5, 4 }, { 4, 5 }, { 5, 5 }, { 10, 4 }, { 11, 4 }, { 10, 5 }, { 11, 5 }, END };
static const P F_SQUINT[] = { { 4, 4 }, { 5, 5 }, { 4, 6 }, { 11, 4 }, { 10, 5 }, { 11, 6 }, END };
static const P F_WORRIED[] = { { 6, 4 }, { 6, 5 }, { 11, 4 }, { 11, 5 }, { 4, 3 }, { 5, 2 }, { 10, 3 }, { 11, 2 }, END };
static const P F_SAD[] = { { 4, 5 }, { 5, 5 }, { 10, 5 }, { 11, 5 }, { 5, 3 }, { 10, 3 }, END };
static const P F_UP[] = { { 5, 4 }, { 10, 4 }, END };
static const P M_SMILE[] = { { 6, 7 }, { 9, 7 }, { 7, 8 }, { 8, 8 }, END };
static const P M_FLAT[] = { { 7, 7 }, { 8, 7 }, END };
static const P M_OPEN[] = { { 7, 7 }, { 8, 7 }, { 7, 8 }, { 8, 8 }, END };
static const P M_WAVY[] = { { 6, 8 }, { 7, 7 }, { 8, 8 }, { 9, 7 }, END };
static const P M_FROWN[] = { { 7, 7 }, { 8, 7 }, { 6, 8 }, { 9, 8 }, END };
static const P M_DOT[] = { { 7, 7 }, END };

static const P A_DOWN[] = { { -1, 7 }, { 16, 7 }, END };
static const P A_CUP[] = { { -1, 7 }, { 16, 8 }, END };
static const P A_CARD[] = { { -1, 7 }, { 16, 5 }, { 17, 4 }, END };
static const P A_PACK_A[] = { { 16, 6 }, END };
static const P A_PACK_B[] = { { 16, 8 }, END };
static const P A_WATCH[] = { { -1, 7 }, { 16, 6 }, END };

/* Props: outline / shade / fill cells. Rectangles are expanded at first use. */
typedef struct { const char *name; P o[MAXP], s[MAXP], f[MAXP]; } Prop;
static Prop PROPS[] = {
    { "cup", { { 17, 7 }, { 18, 7 }, { 19, 7 }, { 17, 8 }, { 19, 8 }, { 20, 8 }, { 17, 9 }, { 19, 9 }, { 20, 9 }, { 17, 10 },
               { 18, 10 }, { 19, 10 }, END }, { { 18, 8 }, { 18, 9 }, END }, { END } },
    { "steamA", { { 18, 5 }, { 17, 4 }, END }, { END }, { END } },
    { "steamB", { { 18, 4 }, { 19, 5 }, END }, { END }, { END } },
    { "card", { END /* rect(17,0,21,3) */ }, { { 18, 1 }, { 19, 1 }, { 20, 1 }, END }, { { 18, 2 }, { 19, 2 }, { 20, 2 }, END } },
    { "bag", { END /* (-4,8) (-3,8) + rect(-5,9,-2,12) */ }, { { -4, 10 }, { -3, 10 }, { -4, 11 }, { -3, 11 }, END }, { END } },
    { "pack", { END /* rect(-4,3,-1,9) */ }, { END /* fill(-3,4,-2,8) */ }, { END } },
    { "speedA", { { -8, 5 }, { -7, 5 }, { -8, 9 }, { -7, 9 }, END }, { END }, { END } },
    { "speedB", { { -8, 7 }, { -7, 7 }, { -6, 7 }, END }, { END }, { END } },
    { "sweat", { { 16, -1 }, { 15, 0 }, { 16, 0 }, END }, { END }, { END } },
    { "watchA", { END /* ring + (19,2) (19,3) (20,3) */ }, { END }, { END } },
    { "watchB", { END /* ring + (19,2) (19,3) (19,4) */ }, { END }, { END } },
    { "bang", { { 1, -6 }, { 1, -5 }, { 1, -4 }, { 1, -2 }, END }, { END }, { END } },
    { "tearA", { { 4, 6 }, END }, { END }, { END } },
    { "tearB", { { 4, 7 }, { 11, 6 }, END }, { END }, { END } },
    { "dropCard", { { 15, 12 }, { 16, 12 }, { 17, 12 }, { 18, 12 }, { 19, 12 }, { 15, 13 }, { 19, 13 }, END },
      { { 16, 13 }, { 17, 13 }, { 18, 13 }, END }, { END } },
    { "dots2", { { 13, -4 }, { 15, -4 }, END }, { END }, { END } },
    { "dots3", { { 13, -4 }, { 15, -4 }, { 17, -4 }, END }, { END }, { END } },
};

static const P WATCH_RING[] = { { 18, 1 }, { 19, 1 }, { 20, 1 }, { 17, 2 }, { 21, 2 }, { 17, 3 }, { 21, 3 }, { 17, 4 },
                                { 21, 4 }, { 18, 5 }, { 19, 5 }, { 20, 5 }, END };

static int append(P *dst, int n, const P *src) {
    for (; !IS_END(*src); src++) dst[n++] = *src;
    dst[n] = (P)END;
    return n;
}
static int rect(P *dst, int n, int x0, int y0, int x1, int y1) {
    for (int x = x0; x <= x1; x++)
        for (int y = y0; y <= y1; y++)
            if (x == x0 || x == x1 || y == y0 || y == y1) dst[n++] = (P){ x, y };
    dst[n] = (P)END;
    return n;
}
static int fill(P *dst, int n, int x0, int y0, int x1, int y1) {
    for (int x = x0; x <= x1; x++)
        for (int y = y0; y <= y1; y++) dst[n++] = (P){ x, y };
    dst[n] = (P)END;
    return n;
}

static Prop *prop(const char *name) {
    for (guint i = 0; i < G_N_ELEMENTS(PROPS); i++)
        if (strcmp(PROPS[i].name, name) == 0) return &PROPS[i];
    g_assert_not_reached();
}

static void build_props(void) {
    rect(prop("card")->o, 0, 17, 0, 21, 3);
    P *b = prop("bag")->o;
    int n = append(b, 0, (const P[]){ { -4, 8 }, { -3, 8 }, END });
    rect(b, n, -5, 9, -2, 12);
    rect(prop("pack")->o, 0, -4, 3, -1, 9);
    fill(prop("pack")->s, 0, -3, 4, -2, 8);
    n = append(prop("watchA")->o, 0, WATCH_RING);
    append(prop("watchA")->o, n, (const P[]){ { 19, 2 }, { 19, 3 }, { 20, 3 }, END });
    n = append(prop("watchB")->o, 0, WATCH_RING);
    append(prop("watchB")->o, n, (const P[]){ { 19, 2 }, { 19, 3 }, { 19, 4 }, END });
}

typedef struct {
    const P *e, *m;
    const char *props[4];
    const P *feet, *ant;
    int dy;
    const P *arm;
    gboolean no_cheek;
} Spec;

static const Spec SPECS[MP_MOCHI_COUNT][2] = {
    [MP_MOCHI_IDLE] = { { F_RELAX, M_SMILE, { "cup", "steamA" }, FEET_A, ANT_UP, 0, A_CUP, FALSE },
                        { F_RELAX, M_SMILE, { "cup", "steamB" }, FEET_A, ANT_UP, 1, A_CUP, FALSE } },
    [MP_MOCHI_READY] = { { F_BIG, M_SMILE, { "card", "bag" }, FEET_A, ANT_UP, 0, A_CARD, FALSE },
                         { F_BIG, M_FLAT, { "card", "bag" }, FEET_A, ANT_UP, -1, A_CARD, FALSE } },
    [MP_MOCHI_RUN] = { { F_SQUINT, M_OPEN, { "pack", "speedA", "sweat" }, FEET_B, ANT_LEFT, 0, A_PACK_A, FALSE },
                       { F_SQUINT, M_OPEN, { "pack", "speedB" }, FEET_C, ANT_UP, -1, A_PACK_B, FALSE } },
    [MP_MOCHI_DEADLINE_PASSED] = { { F_WORRIED, M_WAVY, { "watchA", "bang" }, FEET_A, ANT_UP, 0, A_WATCH, FALSE },
                                   { F_WORRIED, M_WAVY, { "watchB" }, FEET_A, ANT_UP, 0, A_WATCH, FALSE } },
    [MP_MOCHI_MISSED] = { { F_SAD, M_FROWN, { "tearA", "dropCard" }, FEET_A, ANT_DROOP, 1, A_DOWN, FALSE },
                          { F_SAD, M_FROWN, { "tearB", "dropCard" }, FEET_A, ANT_DROOP, 1, A_DOWN, FALSE } },
    [MP_MOCHI_UNKNOWN] = { { F_UP, M_DOT, { "dots2" }, FEET_A, ANT_UP, 0, A_DOWN, TRUE },
                           { F_UP, M_DOT, { "dots3" }, FEET_A, ANT_LEFT, 0, A_DOWN, TRUE } },
};

/* Grid over a generous area (props + dy stay well inside); 0 = empty. */
#define GX0 (-12)
#define GY0 (-12)
#define GW 40
#define GH 32
typedef struct { MpCell cells[GW * GH]; guint n; } Frame;
static Frame FRAMES[MP_MOCHI_COUNT][2];

static void put(char *grid, int x, int y, MpInk ink) {
    int gx = x - GX0, gy = y - GY0;
    g_assert(gx >= 0 && gx < GW && gy >= 0 && gy < GH);
    grid[gy * GW + gx] = (char)ink;
}
static void put_all(char *grid, const P *p, int dy, MpInk ink) {
    for (; !IS_END(*p); p++) put(grid, p->x, p->y + dy, ink);
}

/* Same painter's order as the JS: body → belly → cheeks → props (f, s, o) → antenna, feet, arms, eyes, mouth. */
static void build_frame(const Spec *f, Frame *out) {
    char grid[GW * GH] = { 0 };
    for (int y = 0; y < (int)G_N_ELEMENTS(BODY); y++) {
        const char *row = BODY[y];
        const char *a = strchr(row, '#'), *b = strrchr(row, '#');
        if (!a) continue;
        for (int x = (int)(a - row); x <= (int)(b - row); x++) put(grid, x, y + f->dy, row[x] == '#' ? MP_INK_OUTLINE : MP_INK_FILL);
    }
    for (int x = 6; x <= 9; x++)
        for (int y = 10; y <= 11; y++) put(grid, x, y + f->dy, MP_INK_SHADE);
    if (!f->no_cheek) {
        put(grid, 3, 6 + f->dy, MP_INK_SHADE);
        put(grid, 12, 6 + f->dy, MP_INK_SHADE);
    }
    for (int i = 0; i < 4 && f->props[i]; i++) {
        const Prop *p = prop(f->props[i]);
        put_all(grid, p->f, f->dy, MP_INK_FILL);
        put_all(grid, p->s, f->dy, MP_INK_SHADE);
        put_all(grid, p->o, f->dy, MP_INK_OUTLINE);
    }
    put_all(grid, f->ant, f->dy, MP_INK_OUTLINE);
    put_all(grid, f->feet, f->dy, MP_INK_OUTLINE);
    put_all(grid, f->arm, f->dy, MP_INK_OUTLINE);
    put_all(grid, f->e, f->dy, MP_INK_OUTLINE);
    put_all(grid, f->m, f->dy, MP_INK_OUTLINE);
    out->n = 0;
    for (int gy = 0; gy < GH; gy++)
        for (int gx = 0; gx < GW; gx++)
            if (grid[gy * GW + gx]) out->cells[out->n++] = (MpCell){ gx + GX0, gy + GY0, (MpInk)grid[gy * GW + gx] };
}

static void build_all(void) {
    build_props();
    for (int s = 0; s < MP_MOCHI_COUNT; s++)
        for (int f = 0; f < 2; f++) build_frame(&SPECS[s][f], &FRAMES[s][f]);
}

const MpCell *mp_mochi_cells(MpMochi s, int frame, guint *n) {
    static gsize once;
    if (g_once_init_enter(&once)) {
        build_all();
        g_once_init_leave(&once, 1);
    }
    g_return_val_if_fail(s >= 0 && s < MP_MOCHI_COUNT && (frame == 0 || frame == 1), NULL);
    *n = FRAMES[s][frame].n;
    return FRAMES[s][frame].cells;
}

/* ---------------------------------------------------------------- 7×7 icons */

static const char *const ICON_NAMES[] = { "home", "route", "settings", "pin", "walk", "metro", "rer", "transfer", "station", "mini", NULL };
static const char *const ICONS[][7] = {
    { "...#...", "..###..", ".#####.", "#######", ".#...#.", ".#.#.#.", ".#####." },
    { "##.....", "##.....", ".#.....", ".####..", "....#..", "....##.", "....##." },
    { ".#.#.#.", "#######", ".##.##.", "###.###", ".##.##.", "#######", ".#.#.#." },
    { ".###...", "#...#..", "#.#.#..", "#...#..", ".#.#...", "..#....", "......." },
    { "...##..", "...##..", "..###..", ".#.##..", "...#.#.", "..#..#.", ".#...#." },
    { ".#####.", "#.....#", "#.#.#.#", "#.....#", "#######", ".#...#.", "#.....#" },
    { "#######", "#.#.#.#", "#######", "#.#.#.#", "#######", ".#...#.", "#.....#" },
    { "..#....", ".######", "..#....", ".......", "....#..", "######.", "....#.." },
    { ".#####.", "#######", "##...##", "##...##", "##...##", "#######", ".#####." },
    { "#######", "#.....#", "#.###.#", "#.###.#", "#.....#", "#######", "......." },
};
static MpCell ICON_CELLS[G_N_ELEMENTS(ICON_NAMES) - 1][49];
static guint ICON_N[G_N_ELEMENTS(ICON_NAMES) - 1];

const char *const *mp_icon_names(void) { return ICON_NAMES; }

static int icon_index(const char *name) {
    for (int i = 0; name && ICON_NAMES[i]; i++)
        if (strcmp(ICON_NAMES[i], name) == 0) return i;
    return -1;
}

const char *const *mp_icon_grid(const char *name) {
    int i = icon_index(name);
    return i < 0 ? NULL : ICONS[i];
}

const MpCell *mp_icon_cells(const char *name, guint *n) {
    static gsize once;
    if (g_once_init_enter(&once)) {
        for (int i = 0; ICON_NAMES[i]; i++) {
            ICON_N[i] = 0;
            for (int y = 0; y < 7; y++)
                for (int x = 0; x < 7; x++)
                    if (ICONS[i][y][x] == '#') ICON_CELLS[i][ICON_N[i]++] = (MpCell){ x, y, MP_INK_OUTLINE };
        }
        g_once_init_leave(&once, 1);
    }
    int i = icon_index(name);
    *n = i < 0 ? 0 : ICON_N[i];
    return i < 0 ? NULL : ICON_CELLS[i];
}

/* ---------------------------------------------------------------- Concept D tokens */

static const MpColorToken COLORS[] = {
    { "shell", 0xE5E3D7 }, { "shellDark", 0xC9C6B4 }, { "shellInk", 0x5E5B4C }, { "lcd", 0xB8C79B },
    { "lcdSecondary", 0x879E72 }, { "lcdHighlight", 0xCBD8AF }, { "pixelSecondary", 0x526B43 },
    { "pixelPrimary", 0x293C27 }, { "paper", 0xF4F2E8 }, { "alert", 0x8A3B2E },
};
static const MpIntToken RADIUS[] = { { "card", 16 }, { "device", 22 }, { "bezel", 14 }, { "lcd", 6 }, { "button", 12 }, { "chip", 6 } };
static const MpIntToken TYPE[] = {
    { "logo", 20 }, { "bubble", 16 }, { "cardTitle", 17 }, { "countdownMobile", 40 }, { "countdownDesktop", 60 },
    { "countdownCompact", 36 }, { "clock", 11 }, { "label", 12 }, { "body", 14 }, { "bodyLarge", 16 },
};

const MpColorToken *mp_color_tokens(guint *n) { *n = G_N_ELEMENTS(COLORS); return COLORS; }
const MpIntToken *mp_radius_tokens(guint *n) { *n = G_N_ELEMENTS(RADIUS); return RADIUS; }
const MpIntToken *mp_type_tokens(guint *n) { *n = G_N_ELEMENTS(TYPE); return TYPE; }

guint32 mp_color(const char *name) {
    for (guint i = 0; i < G_N_ELEMENTS(COLORS); i++)
        if (strcmp(COLORS[i].name, name) == 0) return COLORS[i].rgb;
    return 0;
}
