#!/usr/bin/env bash
# evidence-clean.sh — tear down the browser container for a session
# (or every pr-review-evidence session container with --all).
# Keeps the recorded evidence on disk; only the container is removed.
#
# Usage: evidence-clean.sh [--session ID] [--all]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

session=""
all=0
while [ $# -gt 0 ]; do
  case "$1" in
    --session) session="${2:?--session needs a value}"; shift 2 ;;
    --all) all=1; shift ;;
    *) echo "evidence: unknown argument '$1'" >&2; exit 2 ;;
  esac
done

require_docker

if [ "$all" -eq 1 ]; then
  names="$(docker ps -a --filter label=pr-review-evidence=session --format '{{.Names}}')"
  if [ -z "$names" ]; then echo "evidence: no session containers found" >&2; exit 0; fi
  echo "$names" | xargs docker rm -f >/dev/null
  rm -f "$EVIDENCE_ROOT/.current-session"
  echo "evidence: removed all session containers" >&2
  exit 0
fi

session="$(resolve_session "$session")"
cname="$(container_name "$session")"
docker rm -f "$cname" >/dev/null 2>&1 || true
rm -f "$EVIDENCE_ROOT/.current-session"
echo "evidence: removed container $cname (recordings kept in $(session_dir "$session"))" >&2
