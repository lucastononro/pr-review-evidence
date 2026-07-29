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

## Reaching the app: port collisions on the host

- **The container gets a DIFFERENT app than `curl localhost` on the
  host** — two long-running dev servers can share a port on macOS when
  both set `SO_REUSEADDR` (observed: a static file server and an app
  server both on 8791; host `localhost` hit one, containers via the
  gateway IP hit the other). Symptom: the browser/container sees a 404
  or a completely different app. Fix: serve your app on a distinctive
  high port and verify from inside the session container before
  recording:
  `docker exec <container> curl -s -o /dev/null -w '%{http_code}' http://host.docker.internal:<port>/`.

## Desktop mode

- **`xdotool: unable to open display`** — the X stack isn't up yet; the
  start script waits for it, but after a container restart it takes a
  second. Retry once.
- **Chrome won't start / exits immediately** — it must run with
  `--no-sandbox` (container runs as root); `launch-browser` already does
  this. If you launch Chrome yourself via `exec-gui`, include it.
- **Recording has no cursor** — it should always show (Xvfb renders a
  software cursor into the framebuffer). If it's missing, you're
  accidentally recording a different display — `record-start` targets
  `:99`; don't override it.
- **Clicks land in the wrong place** — stale coordinates. The scene
  changed since your last screenshot (window opened, page scrolled,
  openbox auto-focused). Screenshot again, re-derive coordinates.
- **noVNC page won't load** — the session was started with `--no-live`,
  or something else owns host port 6080. Check with
  `docker port <container>`.
- **`type` is slow** — intentional (80 ms/char) so typing is visible in
  the video. For long non-secret strings use
  `xdo type --delay 15 -- "..."` to speed it up.
- **Segmented video** — every `record-start`/`record-stop` pair writes
  one segment to `raw/`; `finalize` concatenates them in order. Start
  recording once and leave it running unless you truly want segments.
