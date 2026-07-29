# Hosted publishing (Cloudflare)

Turn the local evidence session into PR links anyone *with the password*
can open. One Cloudflare Worker + one R2 bucket; no database — the
password is `HMAC-SHA256(admin_token, session_id)` truncated, recomputed
on every request. HTTPS hides URL paths from anyone sniffing DNS, and
the Worker rejects requests without the key, so the links are safe to
paste into a private PR. (Paste them only into private places — anyone
with the full link can watch.)

## Setup (once, ~5 minutes, free tier)

```bash
# 0. One-time, dashboard-only: dash.cloudflare.com → R2 Object Storage →
#    Enable R2. Requires a payment method on file (anti-abuse gate —
#    the free tier is $0). Without this, bucket creation fails with
#    API code 10042.
cd hosting/cloudflare
npx wrangler login                                    # opens cloudflare.com
npx wrangler r2 bucket create pr-review-evidence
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

- Files live at `<session>/<file>` in the bucket; delete a session's
  objects (or the whole bucket) to take links down without rotating the
  token: `npx wrangler r2 object delete pr-review-evidence <session>/evidence.mp4`
- Free-tier R2 (10 GB, ~1M reads/mo) covers a lot of evidence videos.
- Want your own domain? `wrangler.toml` takes a `routes` entry; the
  worker doesn't care what host it's on.
