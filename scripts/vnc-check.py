#!/usr/bin/env python3
"""Minimal VNC (RFB 3.8) client used by scripts/test-linux.sh. Standard library + macOS /usr/bin/openssl (DES).

It uses the same path as the macOS Screen Sharing app: Mac → 127.0.0.1:5901/5902 → x11vnc → X display → GTK app.
  vnc-check.py auth-wrong <port>                     exit 0 if a wrong password is refused
  vnc-check.py run <port> <passfile> <step>...       log in and run steps; exit 1 if an expect step fails
Steps:
  colors              read the screen, check the app background and LCD colours
  move:X,Y  click:X,Y pointer (click moves the pointer away and back first, like a real mouse)
  type:TEXT           ASCII text, pressing Shift for capitals and shifted symbols like a US keyboard
  key:NAME|0xHEX      press and release one key;  +NAME / -NAME  hold / release (e.g. +Meta_L e -Meta_L)
  cut:TEXT  cut8:TEXT send clipboard text to the server as Latin-1 / as UTF-8
  expectcut:TEXT      wait (up to 25 s) until the server sends this clipboard text (UTF-8 or Latin-1)
  sleep:SECONDS
The password is read from the file and never printed. Only fictional text is used by the tests.
NOT the same as a person typing on the Mac keyboard: Screen Sharing decides itself which key events to send.
"""
import socket
import struct
import subprocess
import sys
import time

KEYSYMS = {"Shift_L": 0xFFE1, "Control_L": 0xFFE3, "Meta_L": 0xFFE7, "Alt_L": 0xFFE9, "Super_L": 0xFFEB,
           "BackSpace": 0xFF08, "Return": 0xFF0D, "dead_acute": 0xFE51, "dead_grave": 0xFE50,
           "dead_circumflex": 0xFE52, "dead_diaeresis": 0xFE57, "space": 0x20, "grave": 0x60}
SHIFTED = set('~!@#$%^&*()_+{}|:"<>?')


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


def keysym(name):
    if name in KEYSYMS:
        return KEYSYMS[name]
    if name.startswith("0x"):
        return int(name, 16)
    if len(name) == 1:
        return ord(name)
    raise SystemExit(f"ERROR: unknown key {name}")


def key_event(s, down, ks):
    s.sendall(struct.pack(">BBxxI", 4, 1 if down else 0, ks))
    time.sleep(0.04)


def tap(s, ks):
    key_event(s, True, ks)
    key_event(s, False, ks)


def type_text(s, text):
    for ch in text:
        shift = ch.isupper() or ch in SHIFTED
        if shift:
            key_event(s, True, KEYSYMS["Shift_L"])
        tap(s, ord(ch))
        if shift:
            key_event(s, False, KEYSYMS["Shift_L"])


def pointer(s, mask, x, y):
    s.sendall(struct.pack(">BBHH", 5, mask, x, y))
    time.sleep(0.08)


def click(s, x, y):
    # A GTK window that appeared under a pointer that never moved ignores the first click (no "enter" event),
    # so move away and back first, as a real mouse does.
    pointer(s, 0, max(x - 40, 0), max(y - 40, 0))
    pointer(s, 0, x, y)
    pointer(s, 1, x, y)
    pointer(s, 0, x, y)
    time.sleep(0.2)


def send_cut(s, data):
    s.sendall(struct.pack(">BxxxI", 6, len(data)) + data)
    time.sleep(0.3)


def read_messages(s, until, want=None, w=0, h=0):
    """Read server messages until `until`; returns (cut texts, framebuffer pixel dict)."""
    cuts, pixels = [], {}
    s.settimeout(0.5)
    while time.time() < until:
        try:
            t = recv_exact(s, 1)[0]
        except socket.timeout:
            continue
        s.settimeout(10)
        if t == 0:
            recv_exact(s, 1)
            for _ in range(struct.unpack(">H", recv_exact(s, 2))[0]):
                x, y, rw, rh, enc = struct.unpack(">HHHHi", recv_exact(s, 12))
                if enc != 0:
                    raise SystemExit(f"ERROR: unexpected encoding {enc}")
                pixels[(x, y, rw, rh)] = recv_exact(s, rw * rh * 4)
            if want == "frame":
                return cuts, pixels
        elif t == 2:
            pass
        elif t == 3:
            recv_exact(s, 3)
            data = recv_exact(s, struct.unpack(">I", recv_exact(s, 4))[0])
            try:
                cuts.append(data.decode("utf-8"))
            except UnicodeDecodeError:
                cuts.append(data.decode("latin-1"))
            if want is not None and want == cuts[-1]:
                return cuts, pixels
        else:
            raise SystemExit(f"ERROR: unexpected VNC message {t}")
        s.settimeout(0.5)
    return cuts, pixels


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
    if mode != "run":
        raise SystemExit("usage: vnc-check.py auth-wrong <port> | run <port> <passfile> <step>...")
    with open(sys.argv[3]) as f:
        password = f.read().strip()
    s, ok = connect(port, password)
    if not ok:
        raise SystemExit("ERROR: correct password refused")
    s.sendall(b"\x01")  # shared session (does not disconnect other viewers)
    w, h = struct.unpack(">HH", recv_exact(s, 4))
    recv_exact(s, 16)
    recv_exact(s, struct.unpack(">I", recv_exact(s, 4))[0])
    print(f"port {port}: logged in, screen {w}x{h}")
    failed = 0
    for step in sys.argv[4:]:
        name, _, arg = step.partition(":")
        if step.startswith("+"):
            key_event(s, True, keysym(step[1:]))
        elif step.startswith("-"):
            key_event(s, False, keysym(step[1:]))
        elif name == "colors":
            s.sendall(struct.pack(">BxxxBBBBHHHBBBxxx", 0, 32, 24, 0, 1, 255, 255, 255, 16, 8, 0))
            s.sendall(struct.pack(">BxHi", 2, 1, 0))
            s.sendall(struct.pack(">BBHHHH", 3, 0, 0, 0, w, h))
            _, pix = read_messages(s, time.time() + 10, "frame")
            bg, lcd = pixel(pix, 5, 5), pixel(pix, 40, 100)
            good = bg == (0xE4, 0xE2, 0xD6) and lcd == (0xB8, 0xC9, 0x9A)
            print(f"  screen colours: background {bg}, LCD {lcd} → {'ok' if good else 'WRONG'}")
            failed |= not good
        elif name in ("move", "click"):
            x, y = map(int, arg.split(","))
            (click if name == "click" else lambda s_, a, b: pointer(s_, 0, a, b))(s, x, y)
        elif name == "type":
            type_text(s, arg)
        elif name == "key":
            tap(s, keysym(arg))
        elif name == "cut":
            send_cut(s, arg.encode("latin-1"))
        elif name == "cut8":
            send_cut(s, arg.encode("utf-8"))
        elif name == "expectcut":
            cuts, _ = read_messages(s, time.time() + 25, arg)
            good = bool(cuts) and cuts[-1] == arg
            print(f"  clipboard sent to the viewer: {'expected text' if good else 'NOT the expected text'}"
                  f" ({len(cuts)} message(s))" + ("" if good else f": {cuts!r} (test text only)"))
            failed |= not good
        elif name == "sleep":
            time.sleep(float(arg))
        else:
            raise SystemExit(f"ERROR: unknown step {step}")
    time.sleep(0.5)
    s.close()
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
