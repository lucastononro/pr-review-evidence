# Changelog

All notable changes to this project are documented here. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/):
the output contract (`manifest.json` schema, session layout) changes only
on MAJOR.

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
