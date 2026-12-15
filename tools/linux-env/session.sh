#!/bin/sh
# Container entry point: virtual X display :1 (1280x800), keyboard map, clipboard bridge and one VNC server.
# The VNC servers start only after the host has written the password file (sh scripts/linux-env.sh run does it),
# so the display is never reachable without a password. The host publishes them on 127.0.0.1 only.
#
# Keyboard mode "mac-option" (port 5901 in the container, 127.0.0.1:5902 on the Mac), the one the reviewer approved
# (2026-12-10): Option (sent by Screen Sharing as Meta or Alt) works like on a Mac:
#   Option+e then e = é, Option+c = ç, Option+i then o = ô, Option+` then a = à, Option+u then u = ü.
# Keys go to X as pressed (no correction), so shifted characters must come with Shift (real keyboards do).
# The former "standard" port (Mac 5901) was switched off after the review: it was not needed.
# No key logging and no clipboard logging (review diagnostics removed after TASK 009-B).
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

# Headless CI (TASK 015-D, MP_NO_VNC=1 from scripts/linux-env.sh on a GitHub runner): no VNC server at all, only
# the virtual display, the keyboard map and the clipboard bridge; the tests drive the app with xdotool.
if [ "${MP_NO_VNC:-0}" = 1 ]; then echo "vnc disabled (headless CI)"; wait $XPID; exit $?; fi

i=0; until [ -s "$HOME/.vnc/passwd" ]; do i=$((i + 1)); [ $i -gt 240 ] && { echo "ERROR: no VNC password" >&2; exit 1; }; sleep 0.5; done
# X11VNC_AVOID_WINDOWS=never: x11vnc 0.9.16 otherwise waits until a viewer has been connected 45 s before it
# creates its clipboard window (a workaround for old login managers); until then copy/paste does nothing.
# -noprimary: only real copies (CLIPBOARD) go to the Mac, not every text selection.
COMMON="-display :1 -rfbauth $HOME/.vnc/passwd -forever -shared -noxdamage -noprimary"
X11VNC_AVOID_WINDOWS=never x11vnc $COMMON -rfbport 5901 -noxkb -nomodtweak \
  -remap Meta_L-ISO_Level3_Shift,Alt_L-ISO_Level3_Shift,Meta_R-ISO_Level3_Shift,Alt_R-ISO_Level3_Shift \
  -o /tmp/metro-pocket/x11vnc-5901.log >/dev/null 2>&1 &
echo "vnc ready"
wait $XPID
