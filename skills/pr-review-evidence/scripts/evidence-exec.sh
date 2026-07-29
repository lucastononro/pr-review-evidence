#!/usr/bin/env bash
# evidence-exec.sh — computer-use primitives against the desktop
# session container. The agent loop is: screenshot → look → act → screenshot.
#
# Usage: evidence-exec.sh [--session ID] <command> [args...]
#
# Perception:
#   screenshot [name]         capture the desktop; prints the HOST path of the
#                             PNG for the agent to view (Read/view the image)
#
# Acting (real X11 input — the cursor visibly moves in the recording):
#   mousemove <x> <y>         move the cursor (visible!)
#   click [button]            click (1=left, 2=middle, 3=right)
#   doubleclick               double-click left button
#   type <text>               type text at a human pace (visible)
#   key <key>                 press a key, e.g. Return, Tab, ctrl+l
#   scroll <n>                scroll n notches (negative = up)
#   drag <x1> <y1> <x2> <y2>  drag with left button
#   xdo <args...>             raw xdotool passthrough
#
# Apps:
#   launch-browser [url]      open Chrome fullscreen on the desktop
#   terminal                  open an xterm on the desktop
#   exec-gui <cmd...>         run any GUI command on the desktop
#
# Recording (ffmpeg x11grab — captures EVERYTHING on the desktop):
#   record-start [file.mp4]   start recording (default: desktop-<ts>.mp4)
#   record-stop               stop and finalize the current recording
#   chapter <text>            flash a title card on screen for ~2s

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

session=""
if [ "${1:-}" = "--session" ]; then session="${2:?--session needs a value}"; shift 2; fi
session="$(resolve_session "$session")"

if [ $# -eq 0 ]; then
  sed -n '2,31p' "$0" >&2
  exit 2
fi

require_docker
cname="$(container_name "$session")"
require_running_container "$cname"
dir="$(session_dir "$session")"

cmd="$1"; shift
log_action "$dir" "$cmd $*"

x() { docker exec -e DISPLAY=:99 "$cname" "$@"; }
xd() { docker exec -e DISPLAY=:99 "$cname" xdotool "$@"; }

case "$cmd" in
  screenshot)
    mkdir -p "$dir/shots"
    name="${1:-shot-$(date -u +%H%M%S)}"
    name="${name%.png}.png"
    x scrot -o "/evidence/shots/$name"
    # Host path — the agent views THIS file.
    echo "$dir/shots/$name"
    ;;
  mousemove)   xd mousemove "$1" "$2" ;;
  click)       xd click "${1:-1}" ;;
  doubleclick) xd click --repeat 2 1 ;;
  type)        xd type --delay 80 -- "$*" ;;
  key)         xd key "$@" ;;
  scroll)      n="${1:-3}"; btn=5; [ "$n" -lt 0 ] && btn=4 && n=$(( -n ))
               for _ in $(seq 1 "$n"); do xd click "$btn"; done ;;
  drag)        xd mousemove "$1" "$2" mousedown 1 mousemove "$3" "$4" mouseup 1 ;;
  xdo)         xd "$@" ;;
  launch-browser)
    chrome="$(x bash -c 'ls -d /ms-playwright/chromium-*/chrome-linux/chrome 2>/dev/null | head -1')"
    docker exec -d -e DISPLAY=:99 "$cname" \
      "$chrome" --no-sandbox --start-maximized --disable-session-crashed-bubble \
      --no-first-run --test-type ${1:+"$1"}
    # --start-maximized is unreliable under openbox on some builds; force it.
    docker exec -d -e DISPLAY=:99 "$cname" bash -c \
      'for _ in $(seq 1 20); do
         ids=$(xdotool search --onlyvisible --class chrom 2>/dev/null) || true
         [ -n "$ids" ] && { xdotool windowsize $ids 1280 720 windowmove $ids 0 0; exit 0; }
         sleep 0.5
       done'
    ;;
  terminal)    docker exec -d -e DISPLAY=:99 "$cname" xterm -fa Monospace -fs 12 ;;
  exec-gui)    docker exec -d -e DISPLAY=:99 "$cname" "$@" ;;
  record-start)
    if x bash -c 'test -f /evidence/.ffmpeg.pid && kill -0 "$(cat /evidence/.ffmpeg.pid)" 2>/dev/null'; then
      echo "evidence: already recording — record-stop first" >&2
      exit 1
    fi
    file="${1:-desktop-$(date -u +%H%M%S).mp4}"
    docker exec -d -e DISPLAY=:99 -w /evidence "$cname" bash -c \
      "ffmpeg -y -loglevel error -f x11grab -video_size 1280x720 -framerate 15 -i :99.0 \
       -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p 'raw/$file' & echo \$! > /evidence/.ffmpeg.pid"
    sleep 1
    echo "evidence: recording to raw/$file" >&2
    ;;
  record-stop)
    x bash -c 'if [ -f /evidence/.ffmpeg.pid ]; then
      pid="$(cat /evidence/.ffmpeg.pid)"
      kill -INT "$pid" 2>/dev/null || true
      for _ in $(seq 1 20); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
      rm -f /evidence/.ffmpeg.pid
    fi'
    ;;
  chapter)
    # Title card rendered ON the desktop, so it appears in the recording.
    docker exec -d -e DISPLAY=:99 "$cname" \
      zenity --info --no-wrap --timeout 2 --title "" --text "$*"
    sleep 0.3
    ;;
  *)
    echo "evidence: unknown command '$cmd' (see script header for commands)" >&2
    exit 2
    ;;
esac
