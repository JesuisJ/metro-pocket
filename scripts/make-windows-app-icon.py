"""Draws the Windows app icon (.ico with 16, 24, 32, 48, 64 and 256 px PNG images) from the approved Mochi v2 pixel cells
(IDLE, frame 0) on a rounded Concept D LCD-green tile with a transparent corner. Standard library only (no Pillow).
Each size is drawn directly with whole-pixel cells (crisp pixel art), never scaled from another size. Mochi needs at
least 22 x 18 px, so the 16 and 24 px images use the app's 7x7 "metro" pixel icon (the one next to the logo) instead.
Usage: python3 -I scripts/make-windows-app-icon.py <mochi-v2-cells.json> <out.ico>"""
import json, struct, sys, zlib

cells = json.load(open(sys.argv[1]))["IDLE"][0]
pts = [(int(x), int(y), k) for x, y, k in (c.split(",") for c in cells)]
INK = {"o": 0x293C27, "s": 0x879E72, "f": 0xCBD8AF}   # pixelPrimary, lcdSecondary, lcdHighlight
BG, EDGE = 0xB8C79B, 0x293C27                          # lcd tile, pixelPrimary outline
min_x, max_x = min(p[0] for p in pts), max(p[0] for p in pts)
min_y, max_y = min(p[1] for p in pts), max(p[1] for p in pts)
gw, gh = max_x - min_x + 1, max_y - min_y + 1
grid = {}
for kind in ("f", "s", "o"):                           # same paint order as the apps
    for x, y, k in pts:
        if k == kind:
            grid[(x - min_x, y - min_y)] = INK[k]


METRO = [".#####.", "#.....#", "#.#.#.#", "#.....#", "#######", ".#...#.", "#.....#"]  # PixelIcons "metro"
metro = {(x, y): EDGE for y, r in enumerate(METRO) for x, ch in enumerate(r) if ch == "#"}


def png(size):
    small = size < 32
    g, w, h = (metro, 7, 7) if small else (grid, gw, gh)
    # 48 / 64 px: 2-px cells (Mochi would be tiny at 80 %); larger sizes: Mochi spans about 80 % of the tile.
    cell = (size - 2) // 7 if small else max(1, (size * 80 // 100) // max(gw, gh), (size - 4) // gw if size <= 64 else 1)
    sprite_w, sprite_h = w * cell, h * cell
    ox, oy = (size - sprite_w) // 2, (size - sprite_h) // 2
    radius = max(2, size * 18 // 100)
    border = max(1, size // 32)
    rows = []
    for py in range(size):
        row = bytearray(b"\x00")
        for px in range(size):
            # rounded tile with a 1-px (scaled) dark edge; transparent outside the corners
            dx = max(radius - px - 1, px - (size - radius), 0)
            dy = max(radius - py - 1, py - (size - radius), 0)
            d2 = dx * dx + dy * dy
            if d2 > radius * radius:
                row += b"\x00\x00\x00\x00"
                continue
            inner = radius - border
            edge = not small and (px < border or py < border or px >= size - border or py >= size - border
                                  or (d2 > inner * inner and (dx or dy)))
            c = EDGE if edge else BG
            if not edge and ox <= px < ox + sprite_w and oy <= py < oy + sprite_h:
                c = g.get(((px - ox) // cell, (py - oy) // cell), c)
            row += bytes((c >> 16 & 255, c >> 8 & 255, c & 255, 255))
        rows.append(bytes(row))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")


sizes = [16, 24, 32, 48, 64, 256]
images = [png(s) for s in sizes]
header = struct.pack("<HHH", 0, 1, len(sizes))
offset = 6 + 16 * len(sizes)
entries = b""
for s, data in zip(sizes, images):
    entries += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32, len(data), offset)
    offset += len(data)
open(sys.argv[2], "wb").write(header + entries + b"".join(images))
if len(sys.argv) > 3:  # optional preview of the 256 px image
    open(sys.argv[3], "wb").write(images[-1])
print(f"icon: {sys.argv[2]} sizes={sizes}")
