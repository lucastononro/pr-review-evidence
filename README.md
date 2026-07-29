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

The manifest + layout are the stable contract any publisher consumes.
Local filesystem is the only built-in sink — deliberately.

## Publishing anywhere (bring your own host)

There is no built-in hosting. For GitHub repos, the bundled
`scripts/evidence-upload-gh.sh` is the zero-infrastructure default: it
uploads the session to the repo's own releases (one `--prerelease` tag
per PR, `pr-<N>-evidence`) and prints PR-ready markdown. GitHub has no
API for PR attachments, and release assets are the only fully-CLI upload
whose URLs render for anyone with repo access — access control is simply
the repo's permissions. Cleanup: `gh release delete <tag> --cleanup-tag --yes`.
(Principles borrowed from [mrshu's gh-pr-image](https://github.com/mrshu/agent-skills/tree/main/plugins/gh-pr-image).)

For anything else, the session dir is the entire integration surface:
after `finalize`, upload `evidence/<session>/` wherever your team keeps
artifacts and paste the link in the PR. Whatever you already have works:

```bash
aws s3 cp --recursive evidence/<session>/ s3://your-bucket/evidence/<session>/
rclone copy evidence/<session>/ your-remote:evidence/<session>/
```

The `manifest.json` carries everything a publisher needs (file paths,
provenance, chapters), so wrapping your upload in a tiny script of your
own gives you a one-command publish step against any host — no password
machinery, no vendor lock-in, nothing to tear down.

## Repo layout

- `skills/pr-review-evidence/` — the skill (`SKILL.md`, `scripts/`, `references/`)
- `docker/Dockerfile` — browser mode: pinned Playwright base + `@playwright/cli` + ffmpeg
- `docker/Dockerfile.desktop` — desktop mode: same base + Xvfb/openbox/x11vnc/noVNC/xdotool/scrot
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
