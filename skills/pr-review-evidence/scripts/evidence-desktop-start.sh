#!/usr/bin/env bash
# evidence-desktop-start.sh — start a DESKTOP-mode recording session:
# build the image if needed, create the session directory, and launch a
# container running a real X11 desktop (Xvfb + openbox + Chrome).
#
# Usage: evidence-desktop-start.sh [--slug NAME] [--no-live]
#
# The desktop is reachable for live viewing at http://localhost:6080/vnc.html
# unless --no-live is given (ports are then not published).
# Prints the session id on the last line.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

DESKTOP_IMAGE="${EVIDENCE_DESKTOP_IMAGE:-pr-review-evidence-desktop:0.1.0}"

slug=""
live=1
while [ $# -gt 0 ]; do
  case "$1" in
    --slug) slug="${2:?--slug needs a value}"; shift 2 ;;
    --no-live) live=0; shift ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "evidence: unknown argument '$1'" >&2; exit 2 ;;
  esac
done

require_docker

if [ -z "$slug" ]; then
  slug="$(git branch --show-current 2>/dev/null || true)"
  slug="${slug:-evidence}"
fi
slug="$(printf '%s' "$slug" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\+/-/g; s/^-\+\|-\+$//g' | cut -c1-40)"
session="${slug}-$(date -u +%Y%m%dT%H%M%SZ)"
cname="$(container_name "$session")"
dir="$(session_dir "$session")"

if ! docker image inspect "$DESKTOP_IMAGE" >/dev/null 2>&1; then
  echo "evidence: building image $DESKTOP_IMAGE (first run only)..." >&2
  docker build -t "$DESKTOP_IMAGE" -f "$(evidence_repo_root)/docker/Dockerfile.desktop" \
    "$(evidence_repo_root)/docker" >&2
fi

if docker ps -a --format '{{.Names}}' | grep -qx "$cname"; then
  echo "evidence: container '$cname' already exists — clean it first" >&2
  exit 1
fi

mkdir -p "$dir/raw" "$dir/shots"

extra_host_args=()
if [ "$(uname -s)" = "Linux" ]; then
  extra_host_args=(--add-host=host.docker.internal:host-gateway)
fi
port_args=()
if [ "$live" -eq 1 ]; then
  port_args=(-p 6080:6080 -p 5900:5900)
fi

docker run -d \
  --name "$cname" \
  --label pr-review-evidence=session \
  --label pr-review-evidence-mode=desktop \
  -v "$dir:/evidence" \
  ${port_args[@]+"${port_args[@]}"} \
  ${extra_host_args[@]+"${extra_host_args[@]}"} \
  "$DESKTOP_IMAGE" >/dev/null

# Wait for the X stack (Xvfb) to accept clients.
for _ in $(seq 1 20); do
  if docker exec "$cname" env DISPLAY=:99 xdotool getdisplaygeometry >/dev/null 2>&1; then
    break
  fi
  sleep 0.5
done

mkdir -p "$EVIDENCE_ROOT"
printf '%s' "$session" > "$EVIDENCE_ROOT/.current-session"
log_action "$dir" "session-start mode=desktop image=$DESKTOP_IMAGE container=$cname"

echo "evidence: session dir: $dir" >&2
echo "evidence: container:   $cname" >&2
if [ "$live" -eq 1 ]; then
  echo "evidence: live view:   http://localhost:6080/vnc.html" >&2
fi
echo "evidence: drive with:  evidence-desktop-exec.sh screenshot|launch-browser|mousemove|click|type|key|record-start|..." >&2
echo "$session"
