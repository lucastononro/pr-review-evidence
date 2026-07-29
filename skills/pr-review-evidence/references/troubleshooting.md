# Troubleshooting

## Docker

- **`docker is not installed` / `daemon is not running`** — install
  Docker Desktop (macOS) or start the service (Linux:
  `sudo systemctl start docker`). Fail closed: skip evidence, note it in
  the PR, move on.
- **First `evidence-start.sh` is slow** — it builds the
  `pr-review-evidence` image (~2 GB pull). Subsequent starts are instant.
  Rebuild manually after upgrading the image tag:
  `docker build -t pr-review-evidence:0.1.0 <skill-repo>/docker`.

## Reaching the app under test

- **App runs on the host** (the default): use
  `http://host.docker.internal:<port>`. Works out of the box on Docker
  Desktop; the start script adds the `host-gateway` mapping on Linux.
  Make sure the dev server binds `0.0.0.0`, not just `localhost` —
  a server bound to `127.0.0.1` refuses container traffic on some
  setups.
- **App runs in another container**: put both on a shared network —
  `docker network create evidence-net`, start your app container with
  `--network evidence-net --name app-under-test`, then start the session
  container with `--network evidence-net` (edit `evidence-start.sh` or
  run the browser container manually) and browse to `http://app-under-test:<port>`.
- **App is remote** (staging URL): just `open` the URL. The container
  has outbound network access by default.
- **HTTPS with a self-signed cert**: pass
  `--ignore-https-errors`-style flags via a playwright-cli config file
  (`.playwright/cli.config.json` in the session dir), or use the HTTP
  dev server instead.

## Recording problems

- **`The browser 'default' is not open`** — you ran a command before
  `open --browser chromium <url>`, or the container was restarted.
  Re-open.
- **`Chromium distribution 'chrome' is not found`** — you forgot
  `--browser chromium` on `open`. The default chrome channel is not
  installed in the image by design.
- **Empty or 0-second video** — `video-start` was never called, or the
  browser crashed mid-session. Check the session dir for partial
  `raw/*.webm`; if none exist, clean and re-record.
- **Several `.webm` files in `raw/`** — normal: Playwright records one
  file per page/popup. `finalize` concatenates them in order.
- **Actions look teleport-fast** — the capture is screencast-based and
  drops idle time. Add pauses (see recording-playbook.md).

## Bind mounts (Docker VMs)

- **Recordings don't appear in the host session dir** — on VM-based
  Docker setups (colima, some Docker Desktop configs) only certain host
  paths are shared with the VM (colima shares `$HOME` by default, NOT
  `/tmp`). If you run the skill from a directory the VM can't see, the
  bind mount silently maps an empty VM-side dir and all captures stay
  trapped inside the container. Fix: run the session from a directory
  under `$HOME`, or add the path to your VM's shared mounts
  (colima: `colima start --mount /tmp:w` or edit `mounts:` in
  `colima.yaml`).

## Sessions

- **`container already exists`** — a previous session wasn't cleaned.
  `evidence-clean.sh` (or `--all` to nuke every session container).
- **Which session am I in?** — `cat evidence/.current-session`. All
  scripts accept `--session <id>` to override.
- **Disk usage** — raw WebMs and MP4s accumulate under `evidence/`.
  Delete old session dirs freely; containers hold no state.
