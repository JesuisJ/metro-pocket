#!/bin/sh
# Métro Pocket — Linux (GTK4) development environment in Docker (TASK 009-B). No VM, nothing installed on the Mac.
#
#   sh scripts/linux-env.sh run        # everything for review: Docker → image → container → build → app window → VNC info
#   sh scripts/linux-env.sh test       # automated checks (build, ctest, ASan/UBSan, Valgrind, window, click, typing, animation)
#   sh scripts/linux-env.sh vnc        # how to connect with macOS Screen Sharing (copies the password to the clipboard)
#   sh scripts/linux-env.sh new-password   # replace the VNC password (never printed)
#   sh scripts/linux-env.sh keylog     # names of the keys the VNC servers received (when started with MP_KEYLOG=1)
#   sh scripts/linux-env.sh restart-app | stop-app | down | status | versions | image
#
# Safety: the container is not privileged, drops all capabilities, cannot gain privileges, runs as the unprivileged
# user "ubuntu", has a 3 GB memory limit, and sees only tools/linux-smoke (read-only). VNC is published on
# 127.0.0.1:5901 and :5902 only (this Mac; 5900 is macOS Screen Sharing's own port), protected by a random password
# stored outside the repository (mode 0600) and never printed.
# Every wait has a time limit; any failure prints "ERROR: …" and exits non-zero.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE=metro-pocket-linux:24.04
NAME=metro-pocket-linux
STATE="$HOME/Library/Caches/metro-pocket/linux"     # outside iCloud and outside the repository
PASSFILE="$STATE/vnc-password"
# 5900 on the Mac belongs to macOS Screen Sharing (when it is enabled), so the Linux display uses 5901 and 5902:
# 5901 = standard VNC keyboard, 5902 = Mac Option keyboard (see tools/linux-env/session.sh). Same screen and password.
VNC_PORT=5901
MAC_PORT=5902
SRC="$ROOT/tools/linux-smoke"
APP=/work/build/mp-smoke
mkdir -p "$STATE"; chmod 700 "$STATE"

die() { echo "ERROR: $*" >&2; exit 1; }
now() { python3 -c 'import time; print(time.time())'; }
# wait_for <seconds> <description> <command…>: poll every 0.5 s, fail with a clear message on timeout.
wait_for() {
  limit=$1; what=$2; shift 2; t0=$(date +%s)
  until "$@" >/dev/null 2>&1; do
    [ $(( $(date +%s) - t0 )) -ge "$limit" ] && die "$what not ready after ${limit}s"
    sleep 0.5
  done
}
inside() { docker exec "$NAME" "$@"; }

ensure_docker() {
  command -v docker >/dev/null || die "docker CLI not found (Docker Desktop is required)"
  if ! docker info >/dev/null 2>&1; then
    [ -d /Applications/Docker.app ] || die "Docker Desktop is not installed"
    echo "Starting Docker Desktop…"
    open -a Docker
    wait_for 180 "Docker daemon" docker info
  fi
  [ "$(docker info --format '{{.Architecture}}')" = x86_64 ] || die "Docker is not x86_64"
}

ensure_image() {
  docker image inspect "$IMAGE" >/dev/null 2>&1 && return 0
  echo "Building image ${IMAGE} (downloads Ubuntu packages, about 250 MB, once)…"
  docker build -t "$IMAGE" "$ROOT/tools/linux-env"
}

container_running() { [ "$(docker inspect -f '{{.State.Running}}' "$NAME" 2>/dev/null)" = true ]; }

ensure_container() {
  if container_running; then return 0; fi
  docker rm "$NAME" >/dev/null 2>&1 || true   # only our own stopped container of the same name
  [ -s "$PASSFILE" ] || make_password
  echo "Starting container ${NAME}…"
  docker run -d --rm --name "$NAME" \
    --memory 3g --memory-swap 3g --cpus 4 --pids-limit 512 \
    --cap-drop ALL --security-opt no-new-privileges \
    -p "127.0.0.1:${VNC_PORT}:5900" -p "127.0.0.1:${MAC_PORT}:5901" -e MP_KEYLOG="${MP_KEYLOG:-0}" \
    -v "$SRC:/src/linux-smoke:ro" \
    "$IMAGE" >/dev/null
  wait_for 30 "virtual display :1" docker exec "$NAME" xdotool getdisplaygeometry
  install_password
  wait_for 30 "VNC servers" sh -c "[ \$(docker exec $NAME pgrep -c -x x11vnc) -eq 2 ]"
  wait_for 30 "VNC port 127.0.0.1:${VNC_PORT} on this Mac" nc -z 127.0.0.1 "$VNC_PORT"
  wait_for 30 "VNC port 127.0.0.1:${MAC_PORT} on this Mac" nc -z 127.0.0.1 "$MAC_PORT"
}

# Random 8-character password (the VNC maximum), written only to the 0600 file, never printed.
make_password() {
  ( umask 077; python3 -c 'import secrets,string; print("".join(secrets.choice(string.ascii_letters+string.digits) for _ in range(8)))' > "$PASSFILE" )
  chmod 600 "$PASSFILE"
}
# Give the VNC servers the password (read from stdin inside the container, never on a command line of the Mac).
# x11vnc reads this file at every login, so a new password works without a restart.
install_password() {
  docker exec -i "$NAME" sh -c 'umask 077; p=$(cat); x11vnc -storepasswd "$p" "$HOME/.vnc/passwd.new" >/dev/null 2>&1 && mv "$HOME/.vnc/passwd.new" "$HOME/.vnc/passwd"' < "$PASSFILE"
}

build_app() {
  echo "Building (CMake + Ninja, inside Linux)…"
  inside sh -c 'cmake -S /src/linux-smoke -B /work/build -G Ninja -DCMAKE_BUILD_TYPE=Debug >/tmp/metro-pocket/cmake.log 2>&1 && ninja -C /work/build >>/tmp/metro-pocket/cmake.log 2>&1' \
    || { inside tail -20 /tmp/metro-pocket/cmake.log >&2; die "build failed"; }
  inside readelf -h "$APP" | grep -q 'Machine:.*X86-64' || die "built file is not a Linux x86-64 executable"
}

app_window() { inside xdotool search --name 'Métro Pocket — Linux smoke'; }

# Stop the app if it runs and wait until its window is gone (never two copies at once).
stop_app() {
  inside pkill -x mp-smoke >/dev/null 2>&1 || return 0
  wait_for 10 "app exit" sh -c "! docker exec $NAME pgrep -x mp-smoke"
}

start_app() { # start_app [log-file-inside-container]
  stop_app
  t0=$(now)
  # dbus-run-session: GtkApplication needs a D-Bus session bus; this gives each run its own private one.
  if [ -n "${1:-}" ]; then
    docker exec -d -e MP_SMOKE_LOG="$1" "$NAME" sh -c "dbus-run-session -- $APP >/tmp/metro-pocket/app.log 2>&1"
  else
    docker exec -d "$NAME" sh -c "dbus-run-session -- $APP >/tmp/metro-pocket/app.log 2>&1"
  fi
  wait_for 30 "app window" app_window
  t1=$(now)
  python3 -c "print(f'{($t1-$t0):.2f}')"
}

print_vnc() {
  cat <<EOF

Linux GTK4 app is running. To see and use it on this Mac:
  1. Open the Screen Sharing app (Spotlight "Screen Sharing", or Finder → Go → Connect to Server…).
  2. Connect to:  vnc://localhost:${VNC_PORT}   (standard keyboard)
             or:  vnc://localhost:${MAC_PORT}   (Mac Option keyboard: Option+e then e = é, Option+c = ç)
  3. Password:    sh scripts/linux-env.sh vnc  copies it to the clipboard (it is never printed)
Only this Mac can connect (127.0.0.1). Copy/paste inside Linux: Ctrl+C / Ctrl+V. Text copied in Linux reaches
the Mac clipboard only from 15 s after connecting (x11vnc rule).
EOF
}

case "${1:-run}" in
  image)   ensure_docker; ensure_image ;;
  run)
    ensure_docker; ensure_image
    if container_running; then MODE=warm; else MODE=cold; fi
    T0=$(now); ensure_container; build_app
    A=$(start_app)
    T1=$(now)
    echo "OK: app window shown ($MODE start: $(python3 -c "print(f'{($T1-$T0):.1f}')") s total, app ${A} s)"
    print_vnc ;;
  restart-app) container_running || die "container not running (sh scripts/linux-env.sh run)"; echo "OK: app window shown in $(start_app) s" ;;
  stop-app) container_running || die "container not running"; if inside pgrep -x mp-smoke >/dev/null; then stop_app; echo "app stopped"; else echo "app was not running"; fi ;;
  vnc)     container_running || die "container not running (sh scripts/linux-env.sh run)"; print_vnc
           tr -d '\n' < "$PASSFILE" | pbcopy && echo "The VNC password is now in the Mac clipboard: paste it into the Screen Sharing password field." ;;
  new-password)
           make_password; if container_running; then install_password; fi
           echo "New VNC password saved in $PASSFILE (not shown). To use it: sh scripts/linux-env.sh vnc" ;;
  keylog)  container_running || die "container not running"
           for p in 5900 5901; do
             if [ "$p" = 5900 ]; then echo "== Mac port ${VNC_PORT} (standard)"; else echo "== Mac port ${MAC_PORT} (Mac Option)"; fi
             inside sh -c "grep -o 'keyboard(down, 0x[0-9a-f]* \"[^\"]*\")' /tmp/metro-pocket/x11vnc-$p.log 2>/dev/null | sed 's/keyboard(down, //' | tail -n ${2:-80} | tr '\n' ' '"; echo
           done ;;
  status)
    docker info >/dev/null 2>&1 && echo "docker: running" || echo "docker: not running"
    container_running && echo "container: running" || echo "container: not running"
    container_running && { app_window >/dev/null 2>&1 && echo "app window: shown" || echo "app window: none"; } || true
    lsof -nP -iTCP:"$VNC_PORT" -iTCP:"$MAC_PORT" -sTCP:LISTEN 2>/dev/null | awk 'NR>1{print "VNC listening on", $9}' | sort -u ;;
  versions)
    ensure_docker; ensure_image; ensure_container
    echo "docker: client $(docker version -f '{{.Client.Version}}') / server $(docker version -f '{{.Server.Version}}'), kernel $(docker info -f '{{.KernelVersion}}')"
    echo "image: $(docker image inspect -f '{{index .RepoDigests 0}}' ubuntu:24.04 2>/dev/null)"
    inside sh -c '. /etc/os-release; echo "os: $PRETTY_NAME, $(uname -m)"
      echo "gcc: $(gcc -dumpfullversion)"; echo "cmake: $(cmake --version | head -1)"; echo "ninja: $(ninja --version)"
      echo "gtk4: $(pkg-config --modversion gtk4)"; echo "glib: $(pkg-config --modversion glib-2.0)"; echo "json-glib: $(pkg-config --modversion json-glib-1.0)"
      echo "valgrind: $(valgrind --version)"; echo "x11vnc: $(dpkg-query -W -f "\${Version}" x11vnc)"; echo "xvfb: $(dpkg-query -W -f "\${Version}" xvfb)"; echo "xdotool: $(dpkg-query -W -f "\${Version}" xdotool)"
      echo "tzdata: $(dpkg-query -W -f "\${Version}" tzdata), TZ=$TZ, now $(date +%Z%z)"' ;;
  test)    sh "$ROOT/scripts/test-linux.sh" ;;
  down)    container_running && docker stop -t 10 "$NAME" >/dev/null && echo "container stopped (image kept)" || echo "container was not running" ;;
  *) echo "usage: $0 run | test | vnc | new-password | keylog | restart-app | stop-app | status | versions | image | down"; exit 2 ;;
esac
