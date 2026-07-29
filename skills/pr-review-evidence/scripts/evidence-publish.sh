#!/usr/bin/env bash
# evidence-publish.sh — upload a session's evidence to the Cloudflare host
# (hosting/cloudflare) and print PR-ready links with the password embedded.
#
# Usage: evidence-publish.sh [--session ID]
#
# Requires:
#   EVIDENCE_PUBLISH_URL    your worker URL, e.g. https://pr-review-evidence.<acct>.workers.dev
#   EVIDENCE_PUBLISH_TOKEN  the ADMIN_TOKEN secret you set with wrangler
#
# The password is stateless: HMAC-SHA256(token, session), first 24 hex chars —
# the worker recomputes it on every request. Revoke everything by rotating
# the token; revoke one session by deleting its files from the bucket.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

session=""
if [ "${1:-}" = "--session" ]; then session="${2:?--session needs a value}"; shift 2; fi
session="$(resolve_session "$session")"
dir="$(session_dir "$session")"

: "${EVIDENCE_PUBLISH_URL:?set EVIDENCE_PUBLISH_URL to your worker URL}"
: "${EVIDENCE_PUBLISH_TOKEN:?set EVIDENCE_PUBLISH_TOKEN to your ADMIN_TOKEN}"
[ -f "$dir/evidence.mp4" ] || { echo "evidence: no evidence.mp4 — run finalize first" >&2; exit 1; }

password="$(printf '%s' "$session" | openssl dgst -sha256 -hmac "$EVIDENCE_PUBLISH_TOKEN" -hex \
  | awk '{print $NF}' | cut -c1-24)"

for f in evidence.mp4 manifest.json; do
  [ -f "$dir/$f" ] || continue
  curl -fsS -X PUT "$EVIDENCE_PUBLISH_URL/$session/$f" \
    -H "authorization: Bearer $EVIDENCE_PUBLISH_TOKEN" \
    -H "content-type: $(file -b --mime-type "$dir/$f")" \
    --data-binary "@$dir/$f" -o /dev/null
done

log_action "$dir" "session-publish url=$EVIDENCE_PUBLISH_URL"

echo "Evidence: $EVIDENCE_PUBLISH_URL/$session/evidence.mp4?key=$password"
echo "Manifest: $EVIDENCE_PUBLISH_URL/$session/manifest.json?key=$password"
