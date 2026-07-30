#!/usr/bin/env bash
# evidence-log.sh — capture a command's output as text evidence:
# API responses, exit codes, test runs, logs. The command runs on the
# HOST from the current directory (usually the target repo); stdout and
# stderr land in logs/<name>.log with the exit code alongside.
#
# Usage: evidence-log.sh [--session ID] <name> <cmd...>
#
# Works in any active session (visual or not). With no active session it
# starts a logs-only one — no container, no Docker required.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

session=""
if [ "${1:-}" = "--session" ]; then session="${2:?--session needs a value}"; shift 2; fi
# Probe directly — resolve_session()'s `exit 1` inside $() kills the
# whole script on macOS bash 3.2 under set -e.
[ -z "$session" ] && [ -f "$EVIDENCE_ROOT/.current-session" ] \
  && session="$(cat "$EVIDENCE_ROOT/.current-session")"
session="${EVIDENCE_SESSION:-$session}"

if [ -z "$session" ]; then
  slug="$(git branch --show-current 2>/dev/null || true)"
  slug="$(printf '%s' "${slug:-evidence}" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\+/-/g; s/^-\+\|-\+$//g' | cut -c1-40)"
  session="${slug}-$(date -u +%Y%m%dT%H%M%SZ)"
  mkdir -p "$(session_dir "$session")"/{raw,shots,logs}
  printf '%s' "$session" > "$EVIDENCE_ROOT/.current-session"
  log_action "$(session_dir "$session")" "session-start mode=logs"
  echo "evidence: logs-only session: $session" >&2
fi

if [ $# -lt 2 ]; then
  echo "usage: evidence-log.sh [--session ID] <name> <cmd...>" >&2
  exit 2
fi

dir="$(session_dir "$session")"
mkdir -p "$dir/logs"
name="$1"; shift
out="$dir/logs/${name%.log}.log"

set +e
"$@" > "$out" 2>&1
code=$?
set -e

cmd_json="$*"
cmd_json="${cmd_json//\\/\\\\}"
cmd_json="${cmd_json//\"/\\\"}"
printf '{"file":"logs/%s","cmd":"%s","exit_code":%d}\n' \
  "$(basename "$out")" "$cmd_json" "$code" >> "$dir/logs/index.jsonl"
log_action "$dir" "log name=$name exit=$code cmd=$*"

echo "$out (exit $code)"
