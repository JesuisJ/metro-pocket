#!/bin/sh
# Métro Pocket — Linux (GTK4) development environment in Docker (TASK 009-B). No VM, nothing installed on the Mac.
#
#   sh scripts/linux-env.sh run        # everything for review: Docker → image → container → build → Métro Pocket window → VNC info
#   sh scripts/linux-env.sh run --scenario=RUN --lang=en   # same, with app options (see: metro-pocket --help)
#   sh scripts/linux-env.sh test       # environment checks (smoke app: build, VNC, keyboard, clipboard, security)
#   sh scripts/test-linux-app.sh       # Métro Pocket Linux MVP checks (TASK 009-C)
#   sh scripts/linux-env.sh vnc        # how to connect with macOS Screen Sharing (copies the password to the clipboard)
#   sh scripts/linux-env.sh new-password   # replace the VNC password (never printed)
#   sh scripts/linux-env.sh restart-app | stop-app | down | status | versions | image
#
# Safety: the container is not privileged, drops all capabilities, cannot gain privileges, runs as the unprivileged
# user "ubuntu", has a 3 GB memory limit, and sees only the folders it builds from, all read-only: apps/linux,
# shared, design/assets/fonts, the Mochi golden file and tools/linux-smoke. VNC is published on
# 127.0.0.1:5902 only (this Mac; 5900 is macOS Screen Sharing's own port), protected by a random password
# stored outside the repository (mode 0600) and never printed.
# Every wait has a time limit; any failure prints "ERROR: …" and exits non-zero.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE=metro-pocket-linux:24.04
NAME=metro-pocket-linux
STATE="${METRO_POCKET_LINUX_STATE:-$HOME/Library/Caches/metro-pocket/linux}"   # outside iCloud and outside the repository
# Headless mode (TASK 015-D): MP_NO_VNC=1, set automatically on GitHub Actions. Same image, container limits, build
# and app; the display is Xvfb only: no VNC server, no published port, no password.
NO_VNC="${MP_NO_VNC:-0}"; [ "${GITHUB_ACTIONS:-}" = true ] && NO_VNC=1
PASSFILE="$STATE/vnc-password"
# 5900 on the Mac belongs to macOS Screen Sharing (when it is enabled). The Linux display uses 5902, the Mac Option
# keyboard mode approved in the TASK 009-B review (see tools/linux-env/session.sh). The former 5901 is switched off.
MAC_PORT=5902
SRC="$ROOT/tools/linux-smoke"
APP=/work/build/mp-smoke
MVP=/work/app/metro-pocket
GOLDEN=apps/macos/Tests/MetroPocketUITests/Golden/mochi-v2-cells.json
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

cpus() { n=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4); [ "$n" -gt 4 ] && n=4; echo "$n"; }   # max 4 (runner: 4)
container_running() { [ "$(docker inspect -f '{{.State.Running}}' "$NAME" 2>/dev/null)" = true ]; }

ensure_container() {
  if container_running; then return 0; fi
  docker rm "$NAME" >/dev/null 2>&1 || true   # only our own stopped container of the same name
  if [ "$NO_VNC" = 1 ]; then PUBLISH=""; else PUBLISH="-p 127.0.0.1:${MAC_PORT}:5901"; [ -s "$PASSFILE" ] || make_password; fi
  echo "Starting container ${NAME}…"
  # shellcheck disable=SC2086
  docker run -d --rm --name "$NAME" -e MP_NO_VNC="$NO_VNC" \
    --memory 3g --memory-swap 3g --cpus "$(cpus)" --pids-limit 512 \
    --cap-drop ALL --security-opt no-new-privileges \
    $PUBLISH \
    -v "$SRC:/src/linux-smoke:ro" \
    -v "$ROOT/apps/linux:/src/linux:ro" -v "$ROOT/shared:/src/shared:ro" \
    -v "$ROOT/design/assets/fonts:/src/fonts:ro" -v "$ROOT/$GOLDEN:/src/golden/mochi-v2-cells.json:ro" \
    "$IMAGE" >/dev/null
  wait_for 30 "virtual display :1" docker exec "$NAME" xdotool getdisplaygeometry
  [ "$NO_VNC" = 1 ] && return 0
  install_password
  wait_for 30 "VNC server" sh -c "[ \$(docker exec $NAME pgrep -c -x x11vnc) -eq 1 ]"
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

# Métro Pocket Linux MVP (apps/linux). Shared data is copied into /work/app/share/metro-pocket at configure time.
build_mvp() {
  echo "Building Métro Pocket (apps/linux, CMake + Ninja, inside Linux)…"
  inside sh -c 'cmake -S /src/linux -B /work/app -G Ninja -DCMAKE_BUILD_TYPE=Debug -DMP_SHARED_DIR=/src/shared -DMP_FONTS_DIR=/src/fonts -DMP_GOLDEN_FILE=/src/golden/mochi-v2-cells.json >/tmp/metro-pocket/mvp-build.log 2>&1 && ninja -C /work/app >>/tmp/metro-pocket/mvp-build.log 2>&1' \
    || { inside tail -30 /tmp/metro-pocket/mvp-build.log >&2; die "Métro Pocket build failed"; }
  inside readelf -h "$MVP" | grep -q 'Machine:.*X86-64' || die "metro-pocket is not a Linux x86-64 executable"
}

mvp_window() { inside xdotool search --name '^Métro Pocket$'; }
stop_mvp() {
  inside pkill -x metro-pocket >/dev/null 2>&1 || return 0
  wait_for 10 "Métro Pocket exit" sh -c "! docker exec $NAME pgrep -x metro-pocket"
}
# start_mvp [app options…]: one copy only; its stderr goes to /tmp/metro-pocket/mvp.log inside the container.
start_mvp() {
  stop_mvp
  t0=$(now)
  docker exec -d "$NAME" dbus-run-session -- sh -c 'exec "$0" "$@" >/tmp/metro-pocket/mvp.log 2>&1' "$MVP" "$@"
  wait_for 30 "Métro Pocket window" mvp_window
  t1=$(now)
  python3 -c "print(f'{($t1-$t0):.2f}')"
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
  2. Connect to:  vnc://localhost:${MAC_PORT}   (Mac keyboard: Option+e then e = é, Option+c = ç, Option+u then u = ü)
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
    shift || true
    T0=$(now); ensure_container; build_mvp
    stop_app
    A=$(start_mvp "$@")
    T1=$(now)
    echo "OK: Métro Pocket window shown ($MODE start: $(python3 -c "print(f'{($T1-$T0):.1f}')") s total, app ${A} s)"
    [ "$NO_VNC" = 1 ] && echo "headless: no VNC (Xvfb only)" || print_vnc ;;
  restart-app) container_running || die "container not running (sh scripts/linux-env.sh run)"; shift
           stop_app; echo "OK: Métro Pocket window shown in $(start_mvp "$@") s" ;;
  smoke)   container_running || die "container not running (sh scripts/linux-env.sh run)"; build_app; stop_mvp
           echo "OK: smoke app window shown in $(start_app) s" ;;
  stop-app) container_running || die "container not running"
           if inside pgrep -x metro-pocket >/dev/null || inside pgrep -x mp-smoke >/dev/null; then stop_mvp; stop_app; echo "app stopped"; else echo "app was not running"; fi ;;
  vnc)     container_running || die "container not running (sh scripts/linux-env.sh run)"; print_vnc
           tr -d '\n' < "$PASSFILE" | pbcopy && echo "The VNC password is now in the Mac clipboard: paste it into the Screen Sharing password field." ;;
  new-password)
           make_password; if container_running; then install_password; fi
           echo "New VNC password saved in $PASSFILE (not shown). To use it: sh scripts/linux-env.sh vnc" ;;
  status)
    docker info >/dev/null 2>&1 && echo "docker: running" || echo "docker: not running"
    container_running && echo "container: running" || echo "container: not running"
    container_running && { mvp_window >/dev/null 2>&1 && echo "Métro Pocket window: shown" || echo "Métro Pocket window: none"; } || true
    lsof -nP -iTCP:"$MAC_PORT" -sTCP:LISTEN 2>/dev/null | awk 'NR>1{print "VNC listening on", $9}' | sort -u ;;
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
  *) echo "usage: $0 run [app options] | test | vnc | new-password | restart-app [app options] | smoke | stop-app | status | versions | image | down"; exit 2 ;;
esac
