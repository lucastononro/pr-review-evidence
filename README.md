# pr-review-evidence

An open-format [Agent Skill](https://agentskills.io) that lets any coding
agent — Kimi Code, Claude Code, Codex, and every harness that reads
`.agents/skills/` — **record video evidence of a PR's changes working at
runtime**.

The agent spins up a headless browser inside a Docker container (nothing
ever appears on your screen), walks the golden path of the change with
chapter markers, and saves a local `evidence.mp4` plus a provenance
`manifest.json` — the agent equivalent of an engineer attaching a
"here it is working" recording to their PR.

```
main agent session (any repo, any harness)
  └─ evidence-start.sh     → Docker container: headless Chromium + playwright-cli + ffmpeg
  └─ evidence-exec.sh …    → open / click / fill / video-start / video-chapter / video-stop
  └─ evidence-finalize.sh  → evidence/<session>/evidence.mp4 + manifest.json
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

## Output contract

Every run produces a self-contained session directory in the target
repo's `evidence/`:

```
evidence/<branch>-<timestamp>/
├── evidence.mp4     # H.264/yuv420p/faststart — plays everywhere, GitHub-ready
├── raw/*.webm       # untouched captures (one per page)
├── manifest.json    # repo, branch, commit, PR URL, harness, model, chapters
└── actions.jsonl    # ordered log of every browser action
```

The manifest + layout are the stable contract a future
publish-to-private-hosting step (and PR-embedded playback) will consume.
Today's sink is the local filesystem only — by design.

## Repo layout

- `skills/pr-review-evidence/` — the skill (`SKILL.md`, `scripts/`, `references/`)
- `docker/Dockerfile` — pinned Playwright base + `@playwright/cli` + ffmpeg
- `install.sh` — symlink installer for the major harnesses

## Design notes

- **Headless by construction**: capture uses Playwright's
  CDP-screencast-based recording, which needs no display at all — the
  user's screen can never be taken over.
- **playwright-cli** (Microsoft's agent-oriented CLI) keeps driving
  token-cheap: snapshot refs instead of screenshots, explicit
  `video-start`/`video-chapter`/`video-stop`.
- **Fail closed**: evidence is never allowed to block a PR. If Docker or
  the app is unavailable, the skill says so and the PR proceeds.
