#!/usr/bin/env bash
# evidence-finalize.sh — finish a recording session: stop any active
# recording, stitch the raw WebM captures, transcode to a PR-ready MP4,
# and write manifest.json with provenance for future publishing.
#
# Usage: evidence-finalize.sh [--session ID]
#
# Output contract (consumed by future hosting/publish sinks):
#   evidence/<session>/evidence.mp4   final video (H.264/yuv420p/faststart)
#   evidence/<session>/raw/*.webm     untouched captures
#   evidence/<session>/manifest.json  provenance metadata
#   evidence/<session>/actions.jsonl  ordered browser-action log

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

# Best-effort: stop recording and close the browser. Fine if already stopped.
docker exec -w /evidence "$cname" playwright-cli video-stop >/dev/null 2>&1 || true
docker exec -w /evidence "$cname" playwright-cli close >/dev/null 2>&1 || true
sleep 1

# Collect captures written to the session root into raw/.
shopt -s nullglob
webms=("$dir"/*.webm)
shopt -u nullglob
if [ ${#webms[@]} -eq 0 ]; then
  echo "evidence: no .webm captures found in $dir — was video-start ever run?" >&2
  exit 1
fi
mv "${webms[@]}" "$dir/raw/"

# Stitch (if several pages were recorded) and transcode, all in-container.
list="$dir/raw/concat.txt"
: > "$list"
for f in "$dir"/raw/*.webm; do
  printf "file '/evidence/raw/%s'\n" "$(basename "$f")" >> "$list"
done

if [ "$(grep -c '^file ' "$list")" -gt 1 ]; then
  docker exec -w /evidence "$cname" ffmpeg -y -v error \
    -f concat -safe 0 -i raw/concat.txt -c copy raw/joined.webm
  src="raw/joined.webm"
else
  src="raw/$(basename "${webms[0]}")"
fi

docker exec -w /evidence "$cname" ffmpeg -y -v error \
  -i "$src" -c:v libx264 -preset medium -crf 22 \
  -pix_fmt yuv420p -movflags +faststart -an evidence.mp4
rm -f "$list" "$dir/raw/joined.webm"

duration="$(docker exec -w /evidence "$cname" ffprobe -v error \
  -show_entries format=duration -of csv=p=0 evidence.mp4 | cut -d. -f1)"
size_bytes="$(stat -f%z "$dir/evidence.mp4" 2>/dev/null || stat -c%s "$dir/evidence.mp4")"
if [ "${duration:-0}" -lt 2 ]; then
  echo "evidence: WARNING — video is ${duration:-0}s long; the recording may be empty" >&2
fi

# Provenance, best-effort: git + gh on the host, env for harness/model.
git_repo="$(git remote get-url origin 2>/dev/null || true)"
git_branch="$(git branch --show-current 2>/dev/null || true)"
git_sha="$(git rev-parse --verify -q HEAD 2>/dev/null || true)"
pr_url="$(gh pr view --json url -q .url 2>/dev/null || true)"

chapters="[]"
if [ -f "$dir/actions.jsonl" ]; then
  # actions.jsonl lines look like: {"ts":"...","cmd":"video-chapter 1. Title"}
  chapters="$(grep 'video-chapter' "$dir/actions.jsonl" \
    | sed -E 's/^.*"cmd":"video-chapter (.*)"\}$/\1/' \
    | awk 'BEGIN{printf "["} {printf "%s\"%s\"", (NR>1?",":""), $0} END{print "]"}')"
fi

cat > "$dir/manifest.json" <<EOF
{
  "schema": "pr-review-evidence/1",
  "session": "$session",
  "created_at": "$(now_utc)",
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

log_action "$dir" "session-finalize video=evidence.mp4 duration=${duration:-0}s"

echo "evidence: video:    $dir/evidence.mp4 (${duration:-?}s)" >&2
echo "evidence: manifest: $dir/manifest.json" >&2
echo "$dir/evidence.mp4"
