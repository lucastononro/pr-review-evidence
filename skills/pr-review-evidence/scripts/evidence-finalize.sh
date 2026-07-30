#!/usr/bin/env bash
# evidence-finalize.sh — finish a recording session: stop any
# active x11grab recording, assemble the final MP4 (concatenating segments
# if record-start ran more than once), and write manifest.json.
#
# Usage: evidence-finalize.sh [--session ID]
#
# Output contract:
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

cname="$(container_name "$session")"
dir="$(session_dir "$session")"

container_running=0
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1 \
   && docker ps --format '{{.Names}}' | grep -qx "$cname"; then
  container_running=1
fi

# Best-effort: stop an in-flight recording.
if [ "$container_running" -eq 1 ]; then
  "$SCRIPT_DIR/evidence-exec.sh" --session "$session" record-stop 2>/dev/null || true
  sleep 1
fi

shopt -s nullglob
segments=("$dir"/raw/*.mp4)
shopt -u nullglob

duration=0
size_bytes=0
if [ ${#segments[@]} -gt 0 ]; then
  if [ ${#segments[@]} -eq 1 ]; then
    cp "${segments[0]}" "$dir/evidence.mp4"
  else
    [ "$container_running" -eq 1 ] || {
      echo "evidence: several segments but no container to concat them — start the session again" >&2; exit 1; }
    list="$dir/raw/concat.txt"
    : > "$list"
    for f in "${segments[@]}"; do
      printf "file '/evidence/raw/%s'\n" "$(basename "$f")" >> "$list"
    done
    docker exec -w /evidence "$cname" ffmpeg -y -v error \
      -f concat -safe 0 -i raw/concat.txt -c copy evidence.mp4
    rm -f "$list"
  fi
  if [ "$container_running" -eq 1 ]; then
    duration="$(docker exec -w /evidence "$cname" ffprobe -v error \
      -show_entries format=duration -of csv=p=0 evidence.mp4 | cut -d. -f1)"
  elif command -v ffprobe >/dev/null 2>&1; then
    duration="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$dir/evidence.mp4" | cut -d. -f1)"
  fi
  size_bytes="$(stat -f%z "$dir/evidence.mp4" 2>/dev/null || stat -c%s "$dir/evidence.mp4")"
  if [ "${duration:-0}" -lt 2 ] && [ "${duration:-0}" -ne 0 ]; then
    echo "evidence: WARNING — video is ${duration:-0}s long; the recording may be empty" >&2
  fi
fi

git_repo="$(git remote get-url origin 2>/dev/null || true)"
git_branch="$(git branch --show-current 2>/dev/null || true)"
git_sha="$(git rev-parse --verify -q HEAD 2>/dev/null || true)"
pr_url="$(gh pr view --json url -q .url 2>/dev/null || true)"

chapters="[]"
if [ -f "$dir/actions.jsonl" ]; then
  chapters="$({ grep '"cmd":"chapter ' "$dir/actions.jsonl" || true; } \
    | sed -E 's/^.*"cmd":"chapter (.*)"\}$/\1/' \
    | awk 'BEGIN{printf "["} {printf "%s\"%s\"", (NR>1?",":""), $0} END{print "]"}')"
fi

logs="[]"
if [ -f "$dir/logs/index.jsonl" ]; then
  logs="$(awk 'BEGIN{printf "["} {printf "%s%s", (NR>1?",":""), $0} END{print "]"}' "$dir/logs/index.jsonl")"
fi

video_json="null"
capture_json='{ "mode": "logs" }'
if [ -f "$dir/evidence.mp4" ]; then
  video_json="{ \"file\": \"evidence.mp4\", \"duration_s\": ${duration:-0}, \"size_bytes\": $size_bytes }"
  capture_json='{ "mode": "desktop", "display": "1280x720", "recorder": "ffmpeg x11grab" }'
fi

cat > "$dir/manifest.json" <<EOF
{
  "schema": "pr-review-evidence/1",
  "session": "$session",
  "created_at": "$(now_utc)",
  "capture": $capture_json,
  "video": $video_json,
  "logs": $logs,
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

log_action "$dir" "session-finalize video=$([ -f "$dir/evidence.mp4" ] && echo evidence.mp4 || echo none) duration=${duration:-0}s"

[ -f "$dir/evidence.mp4" ] && echo "evidence: video:    $dir/evidence.mp4 (${duration:-?}s)" >&2
echo "evidence: manifest: $dir/manifest.json" >&2
[ -f "$dir/evidence.mp4" ] && echo "$dir/evidence.mp4" || echo "$dir/manifest.json"
