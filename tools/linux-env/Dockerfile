# Métro Pocket — Linux development and review image (TASK 009-B).
# Real Linux userland (Ubuntu 24.04 LTS, x86_64) running on Docker Desktop's Linux kernel.
# Build context is this folder only: nothing else from the repository goes into the image.
#   docker build -t metro-pocket-linux:24.04 tools/linux-env     (or: sh scripts/linux-env.sh image)
# Package versions are not pinned one by one (Ubuntu security updates replace them);
# the exact versions of every build are printed by `sh scripts/linux-env.sh versions` and recorded in docs/LINUX_ENV.md.
FROM ubuntu:24.04@sha256:168a88cc61bdd95c8f871e3903d4e0a525e340c2b28a70dadd6d1503ecc7c391

ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      build-essential cmake ninja-build pkg-config \
      libgtk-4-dev libjson-glib-dev \
      xvfb x11vnc xdotool x11-apps \
      tzdata valgrind fonts-dejavu-core ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# Software rendering: the virtual display has no GPU (GL off, cairo renderer). Paris time zone like the other platforms.
# GTK_A11Y=none: the accessibility bus (at-spi2-core) is not in this image yet; accessibility is checked in TASK 009-C.
ENV LANG=C.UTF-8 TZ=Europe/Paris GSK_RENDERER=cairo GDK_DEBUG=gl-disable GTK_A11Y=none DISPLAY=:1

COPY session.sh /usr/local/bin/metro-pocket-session
COPY xkb /usr/local/share/metro-pocket/xkb
COPY clipbridge.c /usr/local/src/clipbridge.c
RUN chmod 0755 /usr/local/bin/metro-pocket-session \
 && cc -std=c11 -D_GNU_SOURCE -Wall -Wextra -Werror -O2 /usr/local/src/clipbridge.c -o /usr/local/bin/metro-pocket-clipbridge -lX11

# Ubuntu 24.04 ships an unprivileged user "ubuntu" (uid 1000). Everything runs as that user; builds go to /work.
RUN install -d -o ubuntu -g ubuntu -m 0755 /work
USER ubuntu
WORKDIR /work
CMD ["/usr/local/bin/metro-pocket-session"]
