#!/usr/bin/env bash
# Container entrypoint for desktop mode: bring up the X11 stack and idle.
# The agent then drives everything via `docker exec` (see
# evidence-desktop-exec.sh). Recording is ffmpeg x11grab, started on
# demand by the exec script — not here — so idle sessions cost nothing.
set -e

export DISPLAY=:99

# Virtual framebuffer: 1280x720x24 — matches the default recording size.
Xvfb :99 -screen 0 1280x720x24 &
sleep 1

# Minimal window manager (focus, raise, move windows; no desktop chrome).
openbox &

# VNC access to the desktop (localhost-auth-free; the container is the
# trust boundary, same as the rest of the skill).
x11vnc -display :99 -forever -shared -nopw -rfbport 5900 -quiet &

# noVNC: watch the desktop live from a browser at http://localhost:6080/vnc.html
websockify --web /usr/share/novnc 6080 localhost:5900 &

wait -n
