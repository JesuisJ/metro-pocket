#!/bin/sh
# Container entry point: a virtual X display (:1, 1280x800) and a VNC server for it.
# The VNC server starts only after the host has written the password file (sh scripts/linux-env.sh start does it),
# so the display is never reachable without a password. Inside the container it listens on 5900;
# the host publishes it on 127.0.0.1 only (Mac localhost), never on the network.
set -eu
mkdir -p "$HOME/.vnc" /tmp/metro-pocket
Xvfb :1 -screen 0 1280x800x24 -nolisten tcp >/tmp/metro-pocket/xvfb.log 2>&1 &
XPID=$!
# Wait for the display (max 20 s).
i=0; until xdotool getdisplaygeometry >/dev/null 2>&1; do i=$((i + 1)); [ $i -gt 40 ] && { echo "ERROR: Xvfb did not start" >&2; exit 1; }; sleep 0.5; done
echo "display :1 ready"
# Wait for the password written by the host (max 120 s), then start VNC with password authentication.
i=0; until [ -s "$HOME/.vnc/passwd" ]; do i=$((i + 1)); [ $i -gt 240 ] && { echo "ERROR: no VNC password" >&2; exit 1; }; sleep 0.5; done
x11vnc -display :1 -rfbport 5900 -rfbauth "$HOME/.vnc/passwd" -forever -shared -noxdamage -quiet \
  -o /tmp/metro-pocket/x11vnc.log &
echo "vnc ready"
wait $XPID
