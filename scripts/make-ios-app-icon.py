"""Draws the iOS app icon (1024x1024 PNG, no alpha) from the approved Mochi v2 pixel cells
(IDLE, frame 0) on the Concept D LCD green. Standard library only.
Usage: python3 -I scripts/make-ios-app-icon.py <mochi-v2-cells.json> <out.png>"""
import json, struct, sys, zlib

cells = json.load(open(sys.argv[1]))["IDLE"][0]
pts = [(int(x), int(y), k) for x, y, k in (c.split(",") for c in cells)]
INK = {"o": 0x293C27, "s": 0x879E72, "f": 0xCBD8AF}   # pixelPrimary, lcdSecondary, lcdHighlight
BG = 0xB8C79B                                          # lcd
size = 1024
min_x, max_x = min(p[0] for p in pts), max(p[0] for p in pts)
min_y, max_y = min(p[1] for p in pts), max(p[1] for p in pts)
cell = (size * 72 // 100) // max(max_x - min_x + 1, max_y - min_y + 1)
ox = (size - (max_x - min_x + 1) * cell) // 2
oy = (size - (max_y - min_y + 1) * cell) // 2
grid = {}
for kind in ("f", "s", "o"):                           # same paint order as MochiView
    for x, y, k in pts:
        if k == kind:
            grid[(x - min_x, y - min_y)] = INK[k]
rows = []
for py in range(size):
    row = bytearray(b"\x00")
    gy = (py - oy) // cell if py >= oy else -1
    for px in range(size):
        gx = (px - ox) // cell if px >= ox else -1
        c = grid.get((gx, gy), BG)
        row += bytes((c >> 16 & 255, c >> 8 & 255, c & 255))
    rows.append(bytes(row))
def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)) \
      + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
open(sys.argv[2], "wb").write(png)
print(f"icon: {sys.argv[2]} cell={cell}px")
