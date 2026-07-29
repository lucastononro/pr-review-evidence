#!/usr/bin/env bash
# evidence-desktop-finalize.sh — finish a DESKTOP-mode session: stop any
# active x11grab recording, assemble the final MP4 (concatenating segments
# if record-start ran more than once), and write manifest.json.
#
# Usage: evidence-desktop-finalize.sh [--session ID]
#
# Same output contract as browser mode, plus "capture": {"mode": "desktop"}:
#   evidence/<session>/evidence.mp4   final video (H.264/yuv420p)
#   evidence/<session>/raw/*.mp4      untouched x11grab segments
#   evidence/<session>/shots/*.png    screenshots the agent took while working
#   evidence/<session>/manifest.json  provenance metadata
#   evidence/<session>/actions.jsonl  ordered action log

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

session=""
if [ "${1:-}" = "--session" ]; then session="${2:?--session needs a value}"; shift 2; fi
session="$(resolve_session "$session")"

require_docker
cname="$(container_name "$session")"
require_running_container "$cname"
dir="$(session_dir "$session")"

# Best-effort: stop an in-flight recording.
"$SCRIPT_DIR/evidence-desktop-exec.sh" --session "$session" record-stop 2>/dev/null || true
sleep 1

shopt -s nullglob
segments=("$dir"/raw/*.mp4)
shopt -u nullglob
if [ ${#segments[@]} -eq 0 ]; then
  echo "evidence: no .mp4 segments in $dir/raw — was record-start ever run?" >&2
  exit 1
fi

if [ ${#segments[@]} -eq 1 ]; then
  cp "${segments[0]}" "$dir/evidence.mp4"
else
  list="$dir/raw/concat.txt"
  : > "$list"
  for f in "${segments[@]}"; do
    printf "file '/evidence/raw/%s'\n" "$(basename "$f")" >> "$list"
  done
  docker exec -w /evidence "$cname" ffmpeg -y -v error \
    -f concat -safe 0 -i raw/concat.txt -c copy evidence.mp4
  rm -f "$list"
fi

duration="$(docker exec -w /evidence "$cname" ffprobe -v error \
  -show_entries format=duration -of csv=p=0 evidence.mp4 | cut -d. -f1)"
size_bytes="$(stat -f%z "$dir/evidence.mp4" 2>/dev/null || stat -c%s "$dir/evidence.mp4")"
if [ "${duration:-0}" -lt 2 ]; then
  echo "evidence: WARNING — video is ${duration:-0}s long; the recording may be empty" >&2
fi

git_repo="$(git remote get-url origin 2>/dev/null || true)"
git_branch="$(git branch --show-current 2>/dev/null || true)"
git_sha="$(git rev-parse --verify -q HEAD 2>/dev/null || true)"
pr_url="$(gh pr view --json url -q .url 2>/dev/null || true)"

chapters="[]"
if [ -f "$dir/actions.jsonl" ]; then
  chapters="$(grep '"cmd":"chapter ' "$dir/actions.jsonl" \
    | sed -E 's/^.*"cmd":"chapter (.*)"\}$/\1/' \
    | awk 'BEGIN{printf "["} {printf "%s\"%s\"", (NR>1?",":""), $0} END{print "]"}')"
fi

cat > "$dir/manifest.json" <<EOF
{
  "schema": "pr-review-evidence/1",
  "session": "$session",
  "created_at": "$(now_utc)",
  "capture": { "mode": "desktop", "display": "1280x720", "recorder": "ffmpeg x11grab" },
  "video": { "file": "evidence.mp4", "duration_s": ${duration:-0}, "size_bytes": $size_bytes },
  "source": {
    "repo": "${git_repo:-unknown}",
    "branch": "${git_branch:-unknown}",
    "commit": "${git_sha:-unknown}",
    "pr_url": "${pr_url:-unknown}"
  },
  "agent": {
    "harness": "${EVIDENCE_HARNESS:-unknown}",
    "model": "${EVIDENCE_MODEL:-unknown}"
  },
  "chapters": $chapters
}
EOF

log_action "$dir" "session-finalize mode=desktop video=evidence.mp4 duration=${duration:-0}s"

echo "evidence: video:    $dir/evidence.mp4 (${duration:-?}s)" >&2
echo "evidence: manifest: $dir/manifest.json" >&2
echo "$dir/evidence.mp4"
