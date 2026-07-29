#!/usr/bin/env bash
# evidence-start.sh — start a recording session: build the image if needed,
# create the session directory, and launch the headless browser container.
#
# Usage: evidence-start.sh [--slug NAME]
#
# Prints the session id on the last line (also written to
# $EVIDENCE_ROOT/.current-session for the other scripts to pick up).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

slug=""
while [ $# -gt 0 ]; do
  case "$1" in
    --slug) slug="${2:?--slug needs a value}"; shift 2 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "evidence: unknown argument '$1'" >&2; exit 2 ;;
  esac
done

require_docker

# Slug: explicit, else current git branch, else "evidence". Sanitized.
if [ -z "$slug" ]; then
  slug="$(git branch --show-current 2>/dev/null || true)"
  slug="${slug:-evidence}"
fi
slug="$(printf '%s' "$slug" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\+/-/g; s/^-\+\|-\+$//g' | cut -c1-40)"
session="${slug}-$(date -u +%Y%m%dT%H%M%SZ)"
cname="$(container_name "$session")"
dir="$(session_dir "$session")"

# Build the image on first use.
if ! docker image inspect "$EVIDENCE_IMAGE" >/dev/null 2>&1; then
  echo "evidence: building image $EVIDENCE_IMAGE (first run only)..." >&2
  docker build -t "$EVIDENCE_IMAGE" "$(evidence_repo_root)/docker" >&2
fi

if docker ps -a --format '{{.Names}}' | grep -qx "$cname"; then
  echo "evidence: container '$cname' already exists — clean it first" >&2
  exit 1
fi

mkdir -p "$dir/raw"

# host.docker.internal: built into Docker Desktop (macOS/Windows); on Linux
# it needs an explicit host-gateway mapping so the browser can reach a dev
# server running on the host.
extra_host_args=()
if [ "$(uname -s)" = "Linux" ]; then
  extra_host_args=(--add-host=host.docker.internal:host-gateway)
fi

docker run -d \
  --name "$cname" \
  --label pr-review-evidence=session \
  -v "$dir:/evidence" \
  ${extra_host_args[@]+"${extra_host_args[@]}"} \
  "$EVIDENCE_IMAGE" >/dev/null

mkdir -p "$EVIDENCE_ROOT"
printf '%s' "$session" > "$EVIDENCE_ROOT/.current-session"
log_action "$dir" "session-start image=$EVIDENCE_IMAGE container=$cname"

echo "evidence: session dir: $dir" >&2
echo "evidence: container:   $cname" >&2
echo "evidence: drive the browser with: evidence-exec.sh open --browser chromium <url>" >&2
echo "$session"
