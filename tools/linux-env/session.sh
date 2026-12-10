#!/bin/sh
# Container entry point: virtual X display :1 (1280x800), keyboard map, clipboard bridge and two VNC servers.
# The VNC servers start only after the host has written the password file (sh scripts/linux-env.sh run does it),
# so the display is never reachable without a password. The host publishes them on 127.0.0.1 only.
#
# Two keyboard modes (same screen, same password) because the macOS Screen Sharing app's key events are not
# documented and differ by input source:
#   port 5900 (Mac: 5901) "standard": the VNC standard behaviour — the viewer says which character it wants
#             (é, @, 2…) and x11vnc presses whatever produces exactly that character.
#   port 5901 (Mac: 5902) "mac-option": Option (sent as Meta or Alt) works like on a Mac:
#             Option+e then e = é, Option+c = ç, Option+i then o = ô, Option+` then a = à, Option+u then u = ü.
#             Keys go to X as pressed (no correction), so shifted characters must come with Shift (real keyboards do).
# MP_KEYLOG=1: x11vnc also writes the names of received keys to /tmp/metro-pocket/x11vnc-<port>.log (review
#             diagnostics; stays inside the container and is deleted when the container stops).
set -eu
mkdir -p "$HOME/.vnc" /tmp/metro-pocket
# -noreset: by default Xvfb resets (keyboard map back to plain US) whenever its last X client disconnects,
# e.g. right after the keyboard map below is loaded.
Xvfb :1 -screen 0 1280x800x24 -nolisten tcp -noreset >/tmp/metro-pocket/xvfb.log 2>&1 &
XPID=$!
i=0; until xdotool getdisplaygeometry >/dev/null 2>&1; do i=$((i + 1)); [ $i -gt 40 ] && { echo "ERROR: Xvfb did not start" >&2; exit 1; }; sleep 0.5; done
echo "display :1 ready"

# Keyboard map: US Mac layout (Option layer = 3rd level) + every French accented letter in the same group, so x11vnc
# never has to add a key while the user types (GTK drops keys typed during such a keymap change).
setxkbmap -I/usr/local/share/metro-pocket/xkb -layout metropocket -print \
  | xkbcomp -w 0 -I/usr/local/share/metro-pocket/xkb - :1
echo "keyboard map loaded"

# Clipboard bridge (see tools/linux-env/clipbridge.c).
metro-pocket-clipbridge &

i=0; until [ -s "$HOME/.vnc/passwd" ]; do i=$((i + 1)); [ $i -gt 240 ] && { echo "ERROR: no VNC password" >&2; exit 1; }; sleep 0.5; done
DBG=""; [ "${MP_KEYLOG:-0}" = 1 ] && DBG="-debug_keyboard"
# X11VNC_AVOID_WINDOWS=never: x11vnc 0.9.16 otherwise waits until a viewer has been connected 45 s before it
# creates its clipboard window (a workaround for old login managers); until then copy/paste does nothing.
# -noprimary: only real copies (CLIPBOARD) go to the Mac, not every text selection.
COMMON="-display :1 -rfbauth $HOME/.vnc/passwd -forever -shared -noxdamage -noprimary"
X11VNC_AVOID_WINDOWS=never x11vnc $COMMON -rfbport 5900 $DBG -o /tmp/metro-pocket/x11vnc-5900.log >/dev/null 2>&1 &
X11VNC_AVOID_WINDOWS=never x11vnc $COMMON -rfbport 5901 $DBG -noxkb -nomodtweak \
  -remap Meta_L-ISO_Level3_Shift,Alt_L-ISO_Level3_Shift,Meta_R-ISO_Level3_Shift,Alt_R-ISO_Level3_Shift \
  -o /tmp/metro-pocket/x11vnc-5901.log >/dev/null 2>&1 &
echo "vnc ready"
wait $XPID
