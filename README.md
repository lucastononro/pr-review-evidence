# pr-review-evidence

An open-format [Agent Skill](https://agentskills.io) that lets any coding
agent — Kimi Code, Claude Code, Codex, and every harness that reads
`.agents/skills/` — **produce visual review evidence for a PR: narrated
screen recordings and annotated screenshots of changes working at
runtime**.

The agent spins up a real X11 desktop inside a Docker container (nothing
ever appears on your screen), drives it **computer-use style** —
screenshot → look → move a real cursor with `xdotool` → screenshot —
while `ffmpeg x11grab` records the framebuffer in real time. Video for
behavior that reads in motion; stills for static visual states — both
come out of the same session, covering **any GUI app, not just a
browser**. No Playwright anywhere in the capture path. Every run saves
`evidence.mp4` and/or `shots/*.png` plus a provenance `manifest.json` —
the agent equivalent of an engineer attaching "here it is working"
artifacts to their PR.

```
main agent session (any repo, any harness)
  └─ evidence-start.sh     → container: Xvfb + openbox + Chromium + xterm (+ noVNC live view)
  └─ evidence-exec.sh …    → screenshot / mousemove / click / type / key / record-start / chapter
  └─ evidence-finalize.sh  → evidence/<session>/evidence.mp4 + manifest.json
  └─ evidence-upload-gh.sh → optional: publish to the repo's own GitHub releases
  └─ evidence-clean.sh     → container torn down, recordings kept
```

## Requirements

- Docker (Desktop on macOS)
- bash; `git` and optionally `gh` for provenance and release publishing
- The agent must be able to **view images** — screenshots drive the loop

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
<skill>/scripts/evidence-start.sh              # live view: http://localhost:6080/vnc.html
<skill>/scripts/evidence-exec.sh launch-browser http://host.docker.internal:3000
<skill>/scripts/evidence-exec.sh record-start
<skill>/scripts/evidence-exec.sh screenshot    # → PNG path; view it, then act
<skill>/scripts/evidence-exec.sh mousemove 512 384
<skill>/scripts/evidence-exec.sh click
<skill>/scripts/evidence-exec.sh type "hello"
<skill>/scripts/evidence-exec.sh record-stop
<skill>/scripts/evidence-finalize.sh           # → evidence/<session>/evidence.mp4
<skill>/scripts/evidence-clean.sh
```

`host.docker.internal` is how the container reaches a dev server running
on your machine (works on Docker Desktop; the script adds the mapping on
Linux). The recording is real-time and captures everything on the
desktop — cursor included. `terminal` opens an xterm for CLI evidence;
`exec-gui` runs anything else. The container also has node and python3
if you want to run the app *inside* it instead of on the host.

## Output contract

Every run produces a self-contained session directory in the target
repo's `evidence/`:

```
evidence/<branch>-<timestamp>/
├── evidence.mp4     # H.264/yuv420p — plays everywhere, GitHub-ready
├── raw/             # untouched x11grab segments
├── shots/           # screenshots the agent took while working
├── logs/            # captured command output (stdout/stderr + exit codes)
├── manifest.json    # repo, branch, commit, PR URL, harness, model, chapters, logs
└── actions.jsonl    # ordered log of every action
```

The manifest + layout are the stable contract any publisher consumes.
Local filesystem is the only built-in sink — deliberately.

### Non-visual evidence

`scripts/evidence-log.sh` captures command output as first-class
evidence — API responses, exit codes, test runs:

```bash
<skill>/scripts/evidence-log.sh api-health curl -s http://localhost:3000/health
```

With no active visual session it runs **logs-only** — no Docker
required; `finalize` writes a manifest with `"video": null` and the
logs inline. Mixed sessions (video + stills + logs) share one session
dir and one manifest.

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

## Examples

Two self-contained demo apps used to dogfood the skill live in
[`examples/`](examples/README.md) — each merged PR carries its own
skill-recorded evidence.

## Repo layout

- `skills/pr-review-evidence/` — the skill (`SKILL.md`, `scripts/`, `references/`)
- `docker/Dockerfile` + `entrypoint.sh` — Xvfb/openbox/x11vnc/noVNC/xdotool/scrot/ffmpeg + Chromium
- `install.sh` — symlink installer for the major harnesses

## Design notes

- **Contained by construction**: the display is an Xvfb framebuffer
  inside the container — it can never touch your screen. Live watching
  is opt-in via noVNC.
- **Computer-use primitives, harness-agnostic**: `screenshot` (image
  out) + `mousemove`/`click`/`type`/`key` (xdotool in). Any agent that
  can view images and run bash can drive it — the same loop Anthropic's
  computer-use demo uses, no vendor SDK, no Playwright.
- **Fail closed**: evidence is never allowed to block a PR. If Docker or
  the app is unavailable, the skill says so and the PR proceeds.
