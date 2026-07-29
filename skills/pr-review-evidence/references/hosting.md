# Hosted publishing (Cloudflare)

Turn the local evidence session into PR links anyone *with the password*
can open. One Cloudflare Worker + one KV namespace; no database — the
password is `HMAC-SHA256(admin_token, session_id)` truncated, recomputed
on every request. HTTPS hides URL paths from anyone sniffing DNS, and
the Worker rejects requests without the key, so the links are safe to
paste into a private PR. (Paste them only into private places — anyone
with the full link can watch.)

## Setup (once, ~5 minutes, free tier — no payment method needed)

```bash
cd hosting/cloudflare
npx wrangler login                                    # opens cloudflare.com
npx wrangler kv namespace create pr-review-evidence   # paste the printed id into wrangler.toml
npx wrangler secret put ADMIN_TOKEN                   # paste a long random string
npx wrangler deploy                                   # prints your worker URL
```

Then, in your shell profile (the agent needs these):

```bash
export EVIDENCE_PUBLISH_URL="https://pr-review-evidence.<your-subdomain>.workers.dev"
export EVIDENCE_PUBLISH_TOKEN="<the same ADMIN_TOKEN>"
```

Keep the token to yourself: anyone holding it can mint every session's
password. Rotating it invalidates all existing links at once.

## Use

After `evidence-finalize.sh` (either mode):

```bash
evidence-publish.sh
# Evidence: https://...workers.dev/<session>/evidence.mp4?key=<password>
# Manifest: https://...workers.dev/<session>/manifest.json?key=<password>
```

Paste both lines into the PR body. `evidence.mp4` streams with range
requests, so it plays inline in the browser like any hosted video.

## Notes

- Files live at `<session>/<file>` in the namespace; delete a session's
  keys to take links down without rotating the token:
  `npx wrangler kv key delete "<session>/evidence.mp4" --namespace-id <id>`
- Free-tier KV fits evidence workflows comfortably: 25 MB per value
  (videos run ~0.3–5 MB), 1 GB total, 100k reads/day, 1k writes/day.
  Housekeep old sessions if you ever approach the storage cap.
- KV is eventually consistent — a fresh link can 404 at some edges for
  up to ~60s after publish.
- Want your own domain? `wrangler.toml` takes a `routes` entry; the
  worker doesn't care what host it's on.
