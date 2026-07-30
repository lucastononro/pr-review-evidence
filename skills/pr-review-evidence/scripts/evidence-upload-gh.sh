#!/usr/bin/env bash
# evidence-upload-gh.sh — upload a session's evidence to the repo's own
# GitHub releases and print PR-ready markdown.
#
# Principle (from mrshu's gh-pr-image): GitHub has no API for PR
# attachments, and release assets are the only fully-CLI upload whose
# URLs render for anyone with repo access — no hosting to run, no
# passwords; access control is simply the repo's own permissions.
# Conventions: one --prerelease tag per PR (pr-<N>-evidence), cleanup
# with `gh release delete <tag> --cleanup-tag --yes`.
#
# Usage: evidence-upload-gh.sh [--session ID]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

session=""
if [ "${1:-}" = "--session" ]; then session="${2:?--session needs a value}"; shift 2; fi
session="$(resolve_session "$session")"
dir="$(session_dir "$session")"
[ -f "$dir/manifest.json" ] || { echo "evidence: no manifest.json — run finalize first" >&2; exit 1; }

command -v gh >/dev/null || { echo "evidence: gh CLI required" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "evidence: run gh auth login first" >&2; exit 1; }

repo="$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)" || {
  echo "evidence: not inside a GitHub repo — upload the session dir manually" >&2; exit 1; }
pr="$(gh pr view --json number -q .number 2>/dev/null || true)"
tag="pr-${pr:-$(date -u +%Y%m%dT%H%M%SZ)}-evidence"

gh release view "$tag" --repo "$repo" >/dev/null 2>&1 \
  || gh release create "$tag" --repo "$repo" --prerelease \
       --title "Evidence ($tag)" --notes "Uploaded by the pr-review-evidence skill. Delete with the PR." >/dev/null

files=("$dir/manifest.json")
[ -f "$dir/evidence.mp4" ] && files+=("$dir/evidence.mp4")
for f in "$dir"/shots/*.png "$dir"/logs/*.log; do [ -e "$f" ] && files+=("$f"); done
gh release upload "$tag" "${files[@]}" --repo "$repo" --clobber

log_action "$dir" "session-upload-gh repo=$repo tag=$tag"

base="https://github.com/$repo/releases/download/$tag"
[ -f "$dir/evidence.mp4" ] && echo "**Evidence video:** $base/evidence.mp4"
echo "**Manifest:** $base/manifest.json"
for f in "$dir"/shots/*.png; do
  [ -e "$f" ] && echo "<img src=\"$base/$(basename "$f")\" width=\"800\">"
done
for f in "$dir"/logs/*.log; do
  [ -e "$f" ] && echo "- [\`$(basename "$f")\`]($base/$(basename "$f"))"
done
echo "<!-- cleanup: gh release delete $tag --repo $repo --cleanup-tag --yes -->" >&2
