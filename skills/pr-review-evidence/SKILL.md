---
name: pr-review-evidence
description: 'Record video evidence of a functionality change working at runtime, for attaching to a PR. Use after implementing or altering user-visible functionality, when opening/updating a PR, or whenever the user asks for a demo video, proof-of-change recording, or PR evidence. Two capture modes, both inside Docker (nothing appears on the user screen): "browser" (headless Chromium via playwright-cli, token-cheap, browser-only) and "desktop" (a real X11 desktop driven computer-use style — visible cursor, any app incl. terminals — recorded with ffmpeg x11grab). Produces a local evidence.mp4 plus a provenance manifest, and can optionally publish to a password-gated Cloudflare host for PR links.'
compatibility: Requires Docker. Scripts are bash (macOS/Linux). Desktop mode additionally requires the agent to be able to VIEW images (screenshots drive its action loop). Publishing additionally requires EVIDENCE_PUBLISH_URL and EVIDENCE_PUBLISH_TOKEN (see references/hosting.md).
metadata:
  version: "1.0.0"
---

# PR Review Evidence

Produce the agent equivalent of an engineer's "here it is working" PR
attachment: a narrated-by-chapters screen recording of the changed
functionality, captured in a throwaway Docker container so nothing ever
pops up on the user's screen.

## When to use

- After implementing or altering **user-visible functionality** (UI, API
  responses you can render, CLI output you can show in a terminal, etc.),
  before or while opening the PR.
- Whenever the user asks for evidence, a demo, or a recording.
- Skip (and say why) when the change has no runtime-observable behavior,
  Docker is unavailable, or the app cannot be run. **Never block a PR on
  evidence capture — fail closed.**

## Choose a capture mode

| | **browser** (default) | **desktop** |
|---|---|---|
| What runs | headless Chromium | real X11 desktop (Xvfb + openbox + Chrome + xterm) |
| How you drive it | `playwright-cli` (snapshot refs — cheap, text-only) | computer-use primitives: `screenshot` → look → `mousemove`/`click`/`type` |
| What's in the video | page content only, synthetic chapter cards | **everything**: real cursor moving, real typing, browser chrome, terminals, any GUI app |
| Cost | low tokens | high tokens (screenshots are images you must view) |
| Use when | the change is web UI and you just need proof fast | reviewer should see real interaction; non-browser evidence (CLI in a terminal, desktop flows); multiple apps in one shot |

Browser mode is below; desktop mode is in the next section. Both write the
same session layout and manifest (desktop adds `"capture": {"mode": "desktop"}`).

## Core loop (browser mode)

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

## Core loop (desktop mode — real computer use)

Desktop mode gives you a real X11 desktop (1280x720) in a container and
records the whole framebuffer with `ffmpeg x11grab`: the video shows the
**actual cursor moving**, real typing, browser chrome, terminals — any
GUI app. You drive it exactly like Anthropic's computer-use loop:
**screenshot → look at the image → act → screenshot again.**

1. **Run the app** (same as browser mode; `host.docker.internal` works),
   or run it *inside* the desktop container — it has node, python3, and
   `exec-gui`/`xdo` for anything else.

2. **Start the desktop session** (prints a live-watch noVNC URL the user
   can open to watch you work, without you touching their screen):

   ```bash
   <skill>/scripts/evidence-desktop-start.sh
   # evidence: live view: http://localhost:6080/vnc.html
   ```

3. **Bring up the scene and start recording:**

   ```bash
   <skill>/scripts/evidence-desktop-exec.sh launch-browser http://host.docker.internal:3000
   <skill>/scripts/evidence-desktop-exec.sh record-start
   <skill>/scripts/evidence-desktop-exec.sh chapter "1. Login flow"
   ```

4. **Act through the beats.** Every action moves the real mouse — the
   reviewer watches it happen. Coordinates come from your screenshots:

   ```bash
   <skill>/scripts/evidence-desktop-exec.sh screenshot      # → prints a PNG path; VIEW it
   <skill>/scripts/evidence-desktop-exec.sh mousemove 512 384
   <skill>/scripts/evidence-desktop-exec.sh click
   <skill>/scripts/evidence-desktop-exec.sh type "user@example.com"
   <skill>/scripts/evidence-desktop-exec.sh key Return
   <skill>/scripts/evidence-desktop-exec.sh screenshot      # verify the result
   ```

   Pace yourself: the recording is real-time, so `sleep 1` on the host
   between actions reads as a natural pause. Non-browser beats work too —
   `terminal` opens an xterm, `type`/`key` drive it, and the recording
   shows real terminal interaction.

5. **Stop and finalize:**

   ```bash
   <skill>/scripts/evidence-desktop-exec.sh record-stop
   <skill>/scripts/evidence-desktop-finalize.sh
   <skill>/scripts/evidence-clean.sh
   ```

   Same output contract as browser mode; `shots/` additionally keeps the
   screenshots you took (useful as still images in the PR).

## Publish (optional)

If the user has set up hosted publishing (references/hosting.md — one
Cloudflare Worker + R2, password-gated), offer links instead of a local
path. Run after finalize in either mode:

```bash
<skill>/scripts/evidence-publish.sh   # prints PR-ready ?key= links
```

Paste the printed lines into the PR body — the password travels inside
the link, so reviewers just click. Skip silently when
`EVIDENCE_PUBLISH_URL`/`EVIDENCE_PUBLISH_TOKEN` are unset (hosting not
configured); the local path is the fallback.

## Optional provenance

Set these before `evidence-finalize.sh` so the manifest names its maker:

```bash
export EVIDENCE_HARNESS=kimi-code      # or claude-code, codex, ...
export EVIDENCE_MODEL=kimi-k2          # the model driving this session
```

## Hard rules

- **Browser mode: always `open --browser chromium`** — plain `open` looks
  for Google Chrome, which is intentionally not installed.
- **Desktop mode: never act blind.** Take a `screenshot`, view it, then
  act. Coordinates from an old screenshot are stale the moment anything
  moves — re-screenshot after every navigation or click that changes the
  scene.
- One recording per session dir. For a second take, `evidence-clean.sh`
  and start over — never mix takes.
- Never record secrets: if a page shows credentials, tokens, or personal
  data, stop and re-plan the beats around them. (Desktop mode records
  EVERYTHING on screen — keep secret-bearing windows closed.)
- If anything in the loop fails twice, report the failure and continue
  the PR without evidence. The PR is the deliverable; the video is not.

## Reference material

- `references/recording-playbook.md` — how to plan beats, pacing,
  chapters, what to show and what to skip.
- `references/troubleshooting.md` — Docker Desktop networking, reaching
  apps in other containers, port conflicts, empty videos, desktop-mode
  display issues.
- `references/hosting.md` — optional password-gated publishing
  (Cloudflare Worker + R2) for PR-ready links.
- playwright-cli command help (browser mode):
  `<skill>/scripts/evidence-exec.sh <cmd> --help`
- Desktop primitive list: `<skill>/scripts/evidence-desktop-exec.sh` (no args)
