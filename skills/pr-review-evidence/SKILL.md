---
name: pr-review-evidence
description: Record video evidence of a functionality change working at runtime, for attaching to a PR. Use after implementing or altering user-visible functionality, when opening/updating a PR, or whenever the user asks for a demo video, proof-of-change recording, or PR evidence. Spins up a headless browser in a Docker container (nothing appears on the user's screen), drives it with playwright-cli, and produces a local evidence.mp4 plus a provenance manifest.
compatibility: Requires Docker. Scripts are bash (macOS/Linux).
metadata:
  version: "0.1.0"
---

# PR Review Evidence

Produce the agent equivalent of an engineer's "here it is working" PR
attachment: a narrated-by-chapters screen recording of the changed
functionality, captured in a throwaway Docker container so nothing ever
pops up on the user's screen.

## When to use

- After implementing or altering **user-visible functionality** (UI, API
  responses you can render, CLI output you can show in a browser, etc.),
  before or while opening the PR.
- Whenever the user asks for evidence, a demo, or a recording.
- Skip (and say why) when the change has no runtime-observable behavior,
  Docker is unavailable, or the app cannot be run. **Never block a PR on
  evidence capture — fail closed.**

## Core loop

All commands run from the **target project's** repo root (the repo whose
PR you are evidencing). `<skill>` is this skill's directory — resolve it
relative to this file.

1. **Run the app.** Start the project's dev server or built app and note
   its URL and port. From the browser container, the host machine is
   reachable as `host.docker.internal` — so an app on host port 3000 is
   `http://host.docker.internal:3000`. (See references/troubleshooting.md
   for docker-compose-network and remote-URL alternatives.)

2. **Plan 3–7 beats.** A good evidence video walks the golden path of the
   change: setup state → the new behavior → the visible result. Read
   `references/recording-playbook.md` before recording your first session.

3. **Start the session:**

   ```bash
   <skill>/scripts/evidence-start.sh          # prints a session id
   ```

   First run builds the Docker image (a few minutes); later runs are instant.

4. **Open the browser and start recording.** The `--browser chromium`
   flag is mandatory — the default channel is not installed:

   ```bash
   <skill>/scripts/evidence-exec.sh open --browser chromium http://host.docker.internal:3000
   <skill>/scripts/evidence-exec.sh video-start evidence.webm --size=1280x720
   ```

5. **Perform the beats**, marking each with a chapter card. Use
   `snapshot` to get element refs, then `click`/`fill`/`press`/`goto`.
   Keep the pacing human: short pauses (`eval '() => new Promise(r => setTimeout(r, 1200))'`)
   so viewers can follow.

   ```bash
   <skill>/scripts/evidence-exec.sh video-chapter "1. Login with the new SSO button"
   <skill>/scripts/evidence-exec.sh snapshot
   <skill>/scripts/evidence-exec.sh click e12
   ...
   ```

6. **Stop and finalize:**

   ```bash
   <skill>/scripts/evidence-exec.sh video-stop
   <skill>/scripts/evidence-finalize.sh       # prints path to evidence.mp4
   <skill>/scripts/evidence-clean.sh          # tears the container down
   ```

   `finalize` stitches the raw captures, transcodes to
   `evidence/<session>/evidence.mp4` (H.264, plays everywhere), and writes
   `manifest.json` (repo, branch, commit, PR URL, harness, chapters) —
   the provenance a future publish-to-private-hosting step will consume.

7. **Reference it in the PR.** Put the local path and a one-line summary
   of what the video shows in the PR body, e.g.
   `Evidence: evidence/<session>/evidence.mp4 (45s — new checkout flow, chapters 1–4)`.
   Do not commit the video; add `evidence/` to the repo's `.gitignore`
   or `.git/info/exclude`.

## Optional provenance

Set these before `evidence-finalize.sh` so the manifest names its maker:

```bash
export EVIDENCE_HARNESS=kimi-code      # or claude-code, codex, ...
export EVIDENCE_MODEL=kimi-k2          # the model driving this session
```

## Hard rules

- **Always `open --browser chromium`** — plain `open` looks for Google
  Chrome, which is intentionally not installed.
- One recording per session dir. For a second take, `evidence-clean.sh`
  and start over — never mix takes.
- Never record secrets: if a page shows credentials, tokens, or personal
  data, stop and re-plan the beats around them.
- If anything in the loop fails twice, report the failure and continue
  the PR without evidence. The PR is the deliverable; the video is not.

## Reference material

- `references/recording-playbook.md` — how to plan beats, pacing,
  chapters, what to show and what to skip.
- `references/troubleshooting.md` — Docker Desktop networking, reaching
  apps in other containers, port conflicts, empty videos.
- playwright-cli command help: `<skill>/scripts/evidence-exec.sh <cmd> --help`
