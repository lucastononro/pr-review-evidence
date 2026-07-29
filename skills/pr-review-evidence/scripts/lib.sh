# Shared helpers for the pr-review-evidence skill scripts.
# Sourced by evidence-start/exec/finalize/clean — not meant to be run directly.

set -euo pipefail

EVIDENCE_IMAGE="${EVIDENCE_IMAGE:-pr-review-evidence:0.1.0}"
EVIDENCE_ROOT="${EVIDENCE_ROOT:-$PWD/evidence}"

# Physical path of the repo that contains this script (resolves symlinks,
# so it works when the skill is installed via a symlink farm).
# Resolve the script's PHYSICAL directory first: the skill dir itself may
# be a symlink (e.g. ~/.agents/skills/pr-review-evidence -> repo), and a
# plain `cd ../../../` from the logical path escapes the wrong tree.
evidence_repo_root() {
  local dir
  dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
  cd "$dir/../../.." && pwd -P
}

require_docker() {
  if ! command -v docker >/dev/null 2>&1; then
    echo "evidence: docker is not installed or not on PATH" >&2
    exit 1
  fi
  if ! docker info >/dev/null 2>&1; then
    echo "evidence: docker daemon is not running" >&2
    exit 1
  fi
}

# Resolve the active session id: --session/-s arg, $EVIDENCE_SESSION,
# or the .current-session marker written by evidence-start.sh.
resolve_session() {
  local arg="${1:-}"
  if [ -n "$arg" ]; then printf '%s' "$arg"; return; fi
  if [ -n "${EVIDENCE_SESSION:-}" ]; then printf '%s' "$EVIDENCE_SESSION"; return; fi
  if [ -f "$EVIDENCE_ROOT/.current-session" ]; then
    cat "$EVIDENCE_ROOT/.current-session"
    return
  fi
  echo "evidence: no active session — run evidence-start.sh first" >&2
  exit 1
}

container_name() { printf 'pre-%s' "$1"; }

session_dir() { printf '%s/%s' "$EVIDENCE_ROOT" "$1"; }

require_running_container() {
  local cname="$1"
  if ! docker ps --format '{{.Names}}' | grep -qx "$cname"; then
    echo "evidence: container '$cname' is not running — start a session first" >&2
    exit 1
  fi
}

# Append one browser action to the session's actions.jsonl (host side).
log_action() {
  local dir="$1"; shift
  local ts
  ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  # Minimal JSON string escaping for the joined argv.
  local joined="$*"
  joined="${joined//\\/\\\\}"
  joined="${joined//\"/\\\"}"
  printf '{"ts":"%s","cmd":"%s"}\n' "$ts" "$joined" >> "$dir/actions.jsonl"
}

now_utc() { date -u +%Y-%m-%dT%H:%M:%SZ; }
