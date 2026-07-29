#!/usr/bin/env bash
# evidence-exec.sh — run one playwright-cli command inside the session's
# browser container and log it to the session's actions.jsonl.
#
# Usage: evidence-exec.sh [--session ID] <playwright-cli args...>
# Examples:
#   evidence-exec.sh open --browser chromium http://host.docker.internal:3000
#   evidence-exec.sh video-start evidence.webm --size=1280x720
#   evidence-exec.sh video-chapter "Login flow"
#   evidence-exec.sh click e5
#   evidence-exec.sh video-stop

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

session=""
if [ "${1:-}" = "--session" ]; then session="${2:?--session needs a value}"; shift 2; fi
session="$(resolve_session "$session")"

if [ $# -eq 0 ]; then
  echo "usage: evidence-exec.sh [--session ID] <playwright-cli args...>" >&2
  exit 2
fi

require_docker
cname="$(container_name "$session")"
require_running_container "$cname"

dir="$(session_dir "$session")"
log_action "$dir" "$@"
docker exec -w /evidence "$cname" playwright-cli "$@"
