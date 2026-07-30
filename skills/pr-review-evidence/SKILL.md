---
name: pr-review-evidence
description: 'Produce review evidence for a PR — narrated screen recordings, annotated screenshots, and command-output logs — showing a change working at runtime. Use after implementing or altering functionality, when opening/updating a PR, or whenever the user asks for evidence, a demo, a proof-of-change recording, screenshots, or captured API/CLI output. Visual proof: a real X11 desktop inside a Docker container (nothing appears on the user screen), driven computer-use style — screenshot, move a real cursor, type real keystrokes — while ffmpeg records the framebuffer; any GUI app incl. terminals. Text proof: evidence-log.sh wraps any command and saves stdout/stderr + exit code (no Docker needed). Outputs evidence.mp4 and/or stills and/or logs plus a provenance manifest; the session dir is a stable contract so any external tool can publish it anywhere.'
compatibility: Visual sessions require Docker; log-only sessions do not. Scripts are bash (macOS/Linux). The agent must be able to VIEW images — screenshots drive the visual action loop.
metadata:
  version: "2.2.0"
---

# PR Review Evidence

Produce the agent equivalent of an engineer's "here it is working" PR
attachments — **video when motion matters, stills when a picture
suffices** — captured in a throwaway Docker container so nothing ever
pops up on the user's screen.

## How it works

The container runs a real X11 desktop (Xvfb + openbox + Chromium +
xterm) at 1280x720. You drive it exactly like Anthropic's computer-use
loop — **screenshot → look at the image → act → screenshot again** —
with `xdotool` moving a real cursor and sending real keystrokes, while
`ffmpeg x11grab` records the framebuffer in real time. There is no
Playwright anywhere in the capture path.

Two artifact kinds come out of the same session:

- **Video** (`evidence.mp4`) — for behavior that only reads in motion:
  flows, interactions, animations, CLI sessions. Narrated with on-screen
  chapter cards.
- **Stills** (`shots/*.png`) — for static visual states: a new screen,
  a restyled component, before/after pairs, an error state. Every
  `screenshot` you take while driving is already a first-class
  artifact — name them meaningfully (`shot before-settings`) and they
  upload and embed in the PR as inline images alongside the video.

## When to use

- After implementing or altering **user-visible functionality** (UI, API
  responses you can render, CLI output you can show in a terminal, etc.),
  before or while opening the PR.
- Whenever the user asks for evidence, a demo, a recording, or
  screenshots.
- Skip (and say why) when the change has no runtime-observable behavior,
  Docker is unavailable, or the app cannot be run. **Never block a PR on
  evidence capture — fail closed.**

## Core loop

All commands run from the **target project's** repo root (the repo whose
PR you are evidencing). `<skill>` is this skill's directory — resolve it
relative to this file.

1. **Run the app.** Start the project's dev server or built app and note
   its URL and port. From the container, the host machine is reachable
   as `host.docker.internal` — an app on host port 3000 is
   `http://host.docker.internal:3000` (the dev server must bind
   `0.0.0.0`, not just `localhost`). Or run the app *inside* the
   container — it has node and python3. See
   `references/troubleshooting.md` for docker-network alternatives.

2. **Plan 3–7 beats.** Good evidence walks the golden path of the
   change: setup state → the new behavior → the visible result. Decide
   per beat whether it needs motion (record it) or a still (screenshot
   it) — most sessions want both. Read
   `references/recording-playbook.md` before recording your first
   session.

3. **Start the session** (prints a live-watch noVNC URL the user can
   open to watch you work):

   ```bash
   <skill>/scripts/evidence-start.sh
   # evidence: live view: http://localhost:6080/vnc.html
   ```

   First run builds the Docker image (a few minutes); later runs are
   instant.

4. **Bring up the scene and start recording:**

   ```bash
   <skill>/scripts/evidence-exec.sh launch-browser http://host.docker.internal:3000
   <skill>/scripts/evidence-exec.sh record-start
   <skill>/scripts/evidence-exec.sh chapter "1. Login flow"
   ```

5. **Act through the beats.** Every action moves the real mouse — the
   reviewer watches it happen. Coordinates come from your screenshots;
   re-screenshot after anything that changes the scene, because refs
   and positions from an old frame are stale the moment the DOM or
   layout changes:

   ```bash
   <skill>/scripts/evidence-exec.sh screenshot      # → prints a PNG path; VIEW it
   <skill>/scripts/evidence-exec.sh mousemove 512 384
   <skill>/scripts/evidence-exec.sh click
   <skill>/scripts/evidence-exec.sh type "user@example.com"
   <skill>/scripts/evidence-exec.sh key Return
   <skill>/scripts/evidence-exec.sh screenshot      # verify the result
   ```

   Pace yourself: the recording is real-time, so `sleep 1` on the host
   between actions reads as a natural pause. Non-browser beats work too
   — `terminal` opens an xterm, `type`/`key` drive it, and the
   recording shows real terminal interaction.

6. **Capture stills at the moments that matter.** Any `screenshot`
   whose content a reviewer would want as an image gets a meaningful
   name — it's a PR artifact, not just a navigation aid:

   ```bash
   <skill>/scripts/evidence-exec.sh screenshot settings-new-ui   # → shots/settings-new-ui.png
   ```

7. **Stop and finalize:**

   ```bash
   <skill>/scripts/evidence-exec.sh record-stop
   <skill>/scripts/evidence-finalize.sh       # prints path to evidence.mp4
   <skill>/scripts/evidence-clean.sh          # tears the container down
   ```

   `finalize` assembles `evidence/<session>/evidence.mp4` (H.264, plays
   everywhere) and writes `manifest.json` (repo, branch, commit, PR URL,
   harness, chapters). `shots/` holds the stills, equally first-class.

8. **Reference it in the PR.** Put the video link (or local path), the
   key stills as inline images, and a one-line summary of what they
   show in the PR body. Do not commit the artifacts; add `evidence/` to
   the repo's `.gitignore` or `.git/info/exclude`.

## Non-visual evidence (logs)

Some changes are best proven as text: an API response, an exit code, a
test run, a log line. Wrap the command — stdout, stderr, and the exit
code land in `logs/<name>.log`, join the manifest, and upload with
everything else:

```bash
<skill>/scripts/evidence-log.sh api-health curl -s http://localhost:3000/health
<skill>/scripts/evidence-log.sh e2e-tests npm test
<skill>/scripts/evidence-finalize.sh
```

With no active visual session, `evidence-log.sh` starts a **logs-only
session** — no Docker, no container, no video; `finalize` then writes a
manifest with `"video": null` and `"capture": {"mode": "logs"}`. Mixed
sessions work too: record the desktop demo, then attach the API output
that proves what the UI showed. Run the commands from the target repo
so paths and tooling resolve exactly as they do for you.

## Publish (optional — bring your own host)

There is no built-in hosting. For repos on GitHub, use the bundled
uploader — it publishes to the repo's own releases, so access control is
simply the repo's permissions and nothing needs to be hosted:

```bash
<skill>/scripts/evidence-upload-gh.sh   # prints PR-ready markdown
```

For anything else, the session dir is the whole contract: after
finalize, upload `evidence/<session>/` wherever the user's team keeps
artifacts (S3/GCS bucket, internal CDN) and put the link in the PR body.
Ask the user for their upload mechanism the first time publishing comes
up — do not invent one, and do not commit the video to the repo.

## Optional provenance

Set these before `evidence-finalize.sh` so the manifest names its maker:

```bash
export EVIDENCE_HARNESS=kimi-code      # or claude-code, codex, ...
export EVIDENCE_MODEL=kimi-k2          # the model driving this session
```

## Hard rules

- **Never act blind.** Take a `screenshot`, view it, then act.
  Coordinates from an old screenshot are stale the moment anything
  moves — re-screenshot after every navigation or click that changes
  the scene.
- One recording per session dir. For a second take, `evidence-clean.sh`
  and start over — never mix takes.
- Never record secrets: the capture records EVERYTHING on the desktop.
  Keep secret-bearing windows closed; if credentials appear, stop and
  re-plan the beats around them.
- **Cull `shots/` before finalize.** Every screenshot you took —
  including navigation aids and error pages — uploads and embeds if
  left in place. Delete anything a reviewer shouldn't see before
  running `evidence-finalize.sh`.
- If anything in the loop fails twice, report the failure and continue
  the PR without evidence. The PR is the deliverable; the video is not.

## Reference material

- `references/recording-playbook.md` — how to plan beats, pacing,
  chapters, what to show and what to skip.
- `references/troubleshooting.md` — Docker networking, port conflicts,
  empty videos, display issues.
- Desktop primitive list: `<skill>/scripts/evidence-exec.sh` (no args)
