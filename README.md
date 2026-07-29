# pr-review-evidence

An open-format [Agent Skill](https://agentskills.io) that lets any coding
agent — Kimi Code, Claude Code, Codex, and every harness that reads
`.agents/skills/` — **record video evidence of a PR's changes working at
runtime**.

The agent spins up a Docker container (nothing ever appears on your
screen), walks the golden path of the change, and saves a local
`evidence.mp4` plus a provenance `manifest.json` — the agent equivalent
of an engineer attaching a "here it is working" recording to their PR.

**Two capture modes:**

- **browser** — headless Chromium driven by `playwright-cli`. Token-cheap
  (accessibility snapshots, no images), chapter title cards, browser-only.
- **desktop** — a real X11 desktop (Xvfb + openbox + Chrome + xterm)
  driven computer-use style: the agent takes screenshots, looks at them,
  and moves the **real mouse** with `xdotool`. `ffmpeg x11grab` records
  the whole framebuffer, so the video shows the actual cursor, real
  typing, terminals — any GUI app, not just a browser. Optional live
  noVNC view lets you watch the agent work from your browser.

```
main agent session (any repo, any harness)
  ├─ browser mode
  │   └─ evidence-start.sh / evidence-exec.sh / evidence-finalize.sh
  └─ desktop mode
      └─ evidence-desktop-start.sh / evidence-desktop-exec.sh / evidence-desktop-finalize.sh
           └─ evidence/<session>/evidence.mp4 + manifest.json
  └─ evidence-clean.sh     → container torn down, recordings kept
```

## Requirements

- Docker (Desktop on macOS)
- bash; `git` and optionally `gh` for provenance in the manifest

## Install

```bash
git clone https://github.com/lucastononro/pr-review-evidence.git
cd pr-review-evidence

./install.sh            # into the current repo (project scope)
./install.sh --global   # into your user scope — available in EVERY repo
```

Project scope symlinks into `.claude/skills/` (Claude Code) and
`.agents/skills/` (Codex, Kimi Code, Gemini CLI, Cursor, Amp, OpenCode).
`--global` links the user-level equivalents (`~/.claude/skills`,
`~/.agents/skills`, plus `~/.codex/skills` and `~/.kimi-code/skills`),
so the skill shows up in every session everywhere — including Codex
metadata (`agents/openai.yaml`) for display and implicit invocation.
Cross-harness installer alternative:
`npx skills add lucastononro/pr-review-evidence`.

## Use

Once installed, the agent picks the skill up automatically when you ask
for it — "record evidence for this PR" — or after it finishes a
functionality change. You can also drive it by hand from any repo:

```bash
<skill>/scripts/evidence-start.sh
<skill>/scripts/evidence-exec.sh open --browser chromium http://host.docker.internal:3000
<skill>/scripts/evidence-exec.sh video-start evidence.webm --size=1280x720
<skill>/scripts/evidence-exec.sh video-chapter "1. The new checkout flow"
# ... snapshot / click / fill to walk the change ...
<skill>/scripts/evidence-exec.sh video-stop
<skill>/scripts/evidence-finalize.sh    # → evidence/<session>/evidence.mp4
<skill>/scripts/evidence-clean.sh
```

`host.docker.internal` is how the container browser reaches a dev server
running on your machine (works on Docker Desktop; the script adds the
mapping on Linux).

### Desktop mode (real computer use)

```bash
<skill>/scripts/evidence-desktop-start.sh      # live view: http://localhost:6080/vnc.html
<skill>/scripts/evidence-desktop-exec.sh launch-browser http://host.docker.internal:3000
<skill>/scripts/evidence-desktop-exec.sh record-start
<skill>/scripts/evidence-desktop-exec.sh screenshot   # → PNG path; view it, then act
<skill>/scripts/evidence-desktop-exec.sh mousemove 512 384
<skill>/scripts/evidence-desktop-exec.sh click
<skill>/scripts/evidence-desktop-exec.sh type "hello"
<skill>/scripts/evidence-desktop-exec.sh record-stop
<skill>/scripts/evidence-desktop-finalize.sh   # → evidence/<session>/evidence.mp4
<skill>/scripts/evidence-clean.sh
```

The recording is real-time and captures everything on the desktop —
cursor included. `terminal` opens an xterm for CLI evidence; `exec-gui`
runs anything else. The desktop container also has node and python3 if
you want to run the app *inside* it instead of on the host.

## Output contract

Every run produces a self-contained session directory in the target
repo's `evidence/`:

```
evidence/<branch>-<timestamp>/
├── evidence.mp4     # H.264/yuv420p — plays everywhere, GitHub-ready
├── raw/             # untouched captures (browser: .webm; desktop: .mp4 segments)
├── shots/           # desktop mode only: screenshots the agent took
├── manifest.json    # repo, branch, commit, PR URL, harness, model, chapters
└── actions.jsonl    # ordered log of every browser/desktop action
```

The manifest + layout are the stable contract the publish step (and any
future hosting sink) consumes. Local filesystem is the default sink.

## Hosted publishing (optional)

`hosting/cloudflare/` is a ~50-line Cloudflare Worker + R2 setup that
serves sessions behind a password, so the agent can paste real links into
the PR instead of a local path. Stateless auth: the password is
`HMAC-SHA256(admin_token, session_id)`, embedded in the link as `?key=`;
HTTPS hides the path from DNS sniffers, the Worker rejects everything
without the key.

Setup (~5 minutes, $0):

1. **Enable R2** — one-time, dashboard-only: [dash.cloudflare.com](https://dash.cloudflare.com) →
   *R2 Object Storage* → *Enable R2*. Cloudflare requires a payment
   method on file to activate it (anti-abuse gate, not a charge — the
   free tier, 10 GB + 1M writes/10M reads a month, is $0).
2. Deploy (full commands in
   [`skills/pr-review-evidence/references/hosting.md`](skills/pr-review-evidence/references/hosting.md)):

   ```bash
   cd hosting/cloudflare
   npx wrangler login
   npx wrangler r2 bucket create pr-review-evidence
   npx wrangler secret put ADMIN_TOKEN      # paste a long random string
   npx wrangler deploy
   ```

3. Export for the agent: `EVIDENCE_PUBLISH_URL` (your worker URL) and
   `EVIDENCE_PUBLISH_TOKEN` (the same `ADMIN_TOKEN`).

```bash
<skill>/scripts/evidence-publish.sh
# Evidence: https://...workers.dev/<session>/evidence.mp4?key=<password>
```

## Repo layout

- `skills/pr-review-evidence/` — the skill (`SKILL.md`, `scripts/`, `references/`)
- `docker/Dockerfile` — browser mode: pinned Playwright base + `@playwright/cli` + ffmpeg
- `docker/Dockerfile.desktop` — desktop mode: same base + Xvfb/openbox/x11vnc/noVNC/xdotool/scrot
- `hosting/cloudflare/` — optional password-gated publish target (Worker + R2)
- `install.sh` — symlink installer for the major harnesses

## Design notes

- **Contained by construction**: browser mode's capture is
  CDP-screencast-based (no display at all); desktop mode's display is an
  Xvfb framebuffer inside the container. Neither can touch the user's
  screen — live watching is opt-in via noVNC.
- **playwright-cli** (Microsoft's agent-oriented CLI) keeps browser-mode
  driving token-cheap: snapshot refs instead of screenshots, explicit
  `video-start`/`video-chapter`/`video-stop`.
- **Desktop mode = computer-use primitives, harness-agnostic**:
  `screenshot` (image out) + `mousemove`/`click`/`type`/`key` (xdotool
  in). Any agent that can view images and run bash can drive it — the
  same loop Anthropic's computer-use demo uses, no vendor SDK.
- **Fail closed**: evidence is never allowed to block a PR. If Docker or
  the app is unavailable, the skill says so and the PR proceeds.
