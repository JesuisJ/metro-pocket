#!/usr/bin/env python3
"""Convert an X Window Dump (xwd, 24- or 32-bit-per-pixel TrueColor ZPixmap) from stdin to PNG on stdout.
Used by scripts/test-linux.sh to save screenshots of the Linux virtual display. Standard library only."""
import struct
import sys
import zlib


def xwd_to_rgb(data):
    h = struct.unpack(">25I", data[:100])
    header_size, version, fmt, depth, width, height = h[0], h[1], h[2], h[3], h[4], h[5]
    byte_order, bits_per_pixel, bytes_per_line = h[7], h[11], h[12]
    red_mask, green_mask, blue_mask = h[14], h[15], h[16]
    ncolors = h[19]
    if version != 7 or fmt != 2 or bits_per_pixel not in (24, 32):
        raise SystemExit(f"unsupported xwd: version={version} format={fmt} bpp={bits_per_pixel} depth={depth}")
    pixels = data[header_size + ncolors * 12:]
    order = "<" if byte_order == 0 else ">"

    def shift(mask):
        return (mask & -mask).bit_length() - 1

    bpp = bits_per_pixel // 8
    rs, gs, bs = shift(red_mask), shift(green_mask), shift(blue_mask)
    rows = []
    for y in range(height):
        line = pixels[y * bytes_per_line: y * bytes_per_line + width * bpp]
        if bpp == 4:
            vals = struct.unpack(f"{order}{width}I", line)
        else:  # 3 bytes per pixel
            vals = [int.from_bytes(line[i:i + 3], "little" if byte_order == 0 else "big") for i in range(0, width * 3, 3)]
        row = bytearray()
        for v in vals:
            row += bytes(((v & red_mask) >> rs, (v & green_mask) >> gs, (v & blue_mask) >> bs))
        rows.append(bytes(row))
    return width, height, rows


def png(width, height, rows):
    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF)

    raw = b"".join(b"\x00" + r for r in rows)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    w, hgt, rs = xwd_to_rgb(sys.stdin.buffer.read())
    sys.stdout.buffer.write(png(w, hgt, rs))
