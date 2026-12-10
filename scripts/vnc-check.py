#!/usr/bin/env python3
"""Minimal VNC (RFB 3.8) client used by scripts/test-linux.sh. Standard library + macOS /usr/bin/openssl (DES).

It checks the same path the macOS Screen Sharing app uses: Mac → 127.0.0.1:5901 → x11vnc → X display → GTK app.
  vnc-check.py auth-wrong <port>                      → exit 0 if a wrong password is refused
  vnc-check.py drive <port> <passfile> <bx,by> <fx,fy> → log in, read the screen, click the button once,
                                                         click the field and type 'Gare de l'Est è' as VNC key events
The password is read from the file and never printed.
Not the same as a person typing on the Mac keyboard: Screen Sharing turns Mac keys into these key events itself.
"""
import socket
import struct
import subprocess
import sys
import time


def recv_exact(s, n):
    buf = b""
    while len(buf) < n:
        chunk = s.recv(n - len(buf))
        if not chunk:
            raise SystemExit("ERROR: VNC server closed the connection")
        buf += chunk
    return buf


def des_response(password, challenge):
    # VNC uses the password (8 bytes, zero padded) as a DES key with the bits of each byte reversed.
    key = bytes(int(f"{b:08b}"[::-1], 2) for b in password.encode("latin-1")[:8].ljust(8, b"\0"))
    out = subprocess.run(["/usr/bin/openssl", "enc", "-des-ecb", "-nopad", "-K", key.hex()],
                         input=challenge, capture_output=True, check=True).stdout
    return out[:16]


def connect(port, password):
    s = socket.create_connection(("127.0.0.1", port), timeout=10)
    if not recv_exact(s, 12).startswith(b"RFB 003."):
        raise SystemExit("ERROR: not a VNC server")
    s.sendall(b"RFB 003.008\n")
    n = recv_exact(s, 1)[0]
    types = recv_exact(s, n)
    if 2 not in types:
        raise SystemExit(f"ERROR: VNC password authentication not offered: {list(types)}")
    s.sendall(b"\x02")
    s.sendall(des_response(password, recv_exact(s, 16)))
    ok = struct.unpack(">I", recv_exact(s, 4))[0] == 0
    return s, ok


def key(s, keysym):
    s.sendall(struct.pack(">BBxxI", 4, 1, keysym))
    s.sendall(struct.pack(">BBxxI", 4, 0, keysym))
    time.sleep(0.06)


def click(s, x, y):
    s.sendall(struct.pack(">BBHH", 5, 0, x, y))
    time.sleep(0.05)
    s.sendall(struct.pack(">BBHH", 5, 1, x, y))
    time.sleep(0.05)
    s.sendall(struct.pack(">BBHH", 5, 0, x, y))
    time.sleep(0.2)


def screen(s, w, h):
    # Ask for 32-bit true colour (red at bit 16), raw encoding, then one full update.
    s.sendall(struct.pack(">BxxxBBBBHHHBBBxxx", 0, 32, 24, 0, 1, 255, 255, 255, 16, 8, 0))
    s.sendall(struct.pack(">BxHi", 2, 1, 0))
    s.sendall(struct.pack(">BBHHHH", 3, 0, 0, 0, w, h))
    pixels = {}
    while True:
        t = recv_exact(s, 1)[0]
        if t == 0:
            break
        if t == 2:  # bell
            continue
        raise SystemExit(f"ERROR: unexpected VNC message {t}")
    recv_exact(s, 1)
    for _ in range(struct.unpack(">H", recv_exact(s, 2))[0]):
        x, y, rw, rh, enc = struct.unpack(">HHHHi", recv_exact(s, 12))
        if enc != 0:
            raise SystemExit(f"ERROR: unexpected encoding {enc}")
        data = recv_exact(s, rw * rh * 4)
        pixels[(x, y, rw, rh)] = data
    return pixels


def pixel(pixels, px, py):
    for (x, y, rw, rh), data in pixels.items():
        if x <= px < x + rw and y <= py < y + rh:
            v = struct.unpack("<I", data[((py - y) * rw + (px - x)) * 4:][:4])[0]
            return (v >> 16) & 255, (v >> 8) & 255, v & 255
    return None


def main():
    mode, port = sys.argv[1], int(sys.argv[2])
    if mode == "auth-wrong":
        s, ok = connect(port, "wrong-pw")
        s.close()
        print("wrong password refused" if not ok else "wrong password ACCEPTED")
        sys.exit(0 if not ok else 1)
    password = open(sys.argv[3]).read().strip()
    s, ok = connect(port, password)
    if not ok:
        raise SystemExit("ERROR: correct password refused")
    s.sendall(b"\x01")  # shared session (does not disconnect other viewers)
    w, h = struct.unpack(">HH", recv_exact(s, 4))
    recv_exact(s, 16)
    recv_exact(s, struct.unpack(">I", recv_exact(s, 4))[0])
    print(f"logged in, screen {w}x{h}")
    pix = screen(s, w, h)
    bg, lcd = pixel(pix, 5, 5), pixel(pix, 40, 100)
    print(f"pixel window background {bg}, LCD strip {lcd}")
    bx, by = map(int, sys.argv[4].split(","))
    fx, fy = map(int, sys.argv[5].split(","))
    click(s, bx, by)
    click(s, fx, fy)
    # 'Gare de l'Est è' as X keysyms: ASCII = same code, è = 0x00e8 (Latin-1 keysym).
    for ch in "Gare de l'Est è":
        key(s, ord(ch))
    time.sleep(0.5)
    s.close()
    ok_colors = bg == (0xe4, 0xe2, 0xd6) and lcd == (0xb8, 0xc9, 0x9a)
    sys.exit(0 if ok_colors else 3)


if __name__ == "__main__":
    main()
