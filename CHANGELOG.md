# Changelog

All notable changes to this project are documented here. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/):
the output contract (`manifest.json` schema, session layout) changes only
on MAJOR.

## [2.2.0] - 2026-07-30

### Added

- **Non-visual evidence**: `scripts/evidence-log.sh` captures any
  command's stdout/stderr + exit code into `logs/` — API responses,
  exit codes, test runs. Works in mixed sessions alongside video/stills,
  and standalone: with no active session it starts a logs-only session
  with no Docker required. `finalize` handles video-less sessions
  (`"video": null`, `"capture": {"mode": "logs"}`), the manifest gains
  a `logs` array (additive), and the GitHub uploader ships log files
  with markdown links.

## [2.1.0] - 2026-07-29

### Changed

- Skill reframed from video-only to general visual PR evidence: narrated
  recordings AND annotated screenshots. No functional change — the
  machinery already captured both (`screenshot` primitive, `shots/` in
  the output contract, uploader emits inline `<img>` markdown); the
  SKILL.md/README prompting now teaches agents to plan per-beat whether
  motion or a still tells the story, and to name artifact-worthy
  screenshots meaningfully.

## [2.0.0] - 2026-07-29

### Changed (breaking)

- **Browser mode removed; desktop capture is now the only mode.** The
  Playwright-driven headless-browser capture produced CDP-screencast
  videos (no cursor, teleport-fast actions, browser-only) that read as
  slideshows, not recordings. The xdotool/x11grab desktop capture is
  strictly better evidence, so it's now the whole product — with zero
  Playwright anywhere in the capture path (the base image is used only
  for its preinstalled Chromium and system libraries).
- Scripts renamed to canonical names: `evidence-desktop-*.sh` →
  `evidence-*.sh`. The old `evidence-start.sh`/`evidence-exec.sh`/
  `evidence-finalize.sh` (browser mode) are gone.
- Container image is now `pr-review-evidence:2.0.0` (rebuilt without
  @playwright/cli; uses the base image's bundled Chromium).
- Chapter cards switched from xmessage to zenity (UTF-8 titles render
  correctly), and launch-browser force-maximizes the window (openbox
  ignores --start-maximized on some builds).

## [1.2.0] - 2026-07-29

### Added

- `scripts/evidence-upload-gh.sh`: zero-infrastructure publishing for
  GitHub repos via release assets (one `--prerelease` tag per PR,
  prints PR-ready markdown, cleanup documented). Access control = the
  repo's own permissions; principles borrowed from mrshu's gh-pr-image.

## [1.1.0] - 2026-07-29

### Removed

- The bundled hosted-publishing feature (Cloudflare Worker + R2/KV,
  password-gated links) introduced in 1.0.0 and adjusted in 1.0.1. The
  password-in-URL design traded too much rigor for too little value.
  Publishing is now deliberately bring-your-own: the session dir +
  `manifest.json` contract is the entire integration surface — upload it
  with whatever your team already has (S3/GCS/rclone/GitHub release).
  The removed implementation remains in git history (`feature/kv-hosting`)
  if anyone wants a starting point.

## [1.0.1] - 2026-07-29

### Changed

- Hosting backend switched from Cloudflare R2 to Workers KV: R2 requires
  a payment method on file to activate, KV does not — hosting is now
  fully free with zero account setup beyond `wrangler login`. Limits
  (25 MB/value, 1 GB, 100k reads/day) fit evidence videos comfortably.
  Same endpoints, same auth; range requests are now handled in-worker.

## [1.0.0] - 2026-07-29

First public release.

- **Browser capture mode**: headless Chromium in Docker driven by
  playwright-cli, chapter title cards, WebM stitched and transcoded to
  H.264 MP4.
- **Desktop capture mode**: real X11 desktop (Xvfb + openbox + Chrome +
  xterm) driven computer-use style (screenshot → xdotool), recorded with
  ffmpeg x11grab — visible cursor, any GUI app; optional noVNC live view.
- Session output contract: `evidence/<session>/{evidence.mp4, raw/,
  shots/, manifest.json, actions.jsonl}`, manifest schema
  `pr-review-evidence/1`.
- **Hosted publishing**: password-gated Cloudflare Worker + R2
  (stateless HMAC auth) with `evidence-publish.sh` printing PR-ready links.
- Cross-harness packaging: agentskills.io format, Codex
  `agents/openai.yaml`, `install.sh` symlink installer for project and
  user scope (Claude Code, Codex, Kimi Code, Gemini, Cursor, Amp,
  OpenCode).
