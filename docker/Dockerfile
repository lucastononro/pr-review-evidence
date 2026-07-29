# syntax=docker/dockerfile:1
#
# pr-review-evidence browser container.
#
# Headless browser + agent-friendly CLI + ffmpeg, used by the
# pr-review-evidence skill to record video evidence of a PR's changes.
# Everything runs headless inside the container — nothing ever appears
# on the host's screen. The container idles (`sleep infinity`) and the
# agent drives it via `docker exec` (see skills/pr-review-evidence/scripts).
#
# Pinned on purpose: @playwright/cli and the base image are version-locked
# together because the CLI's bundled playwright-core downloads its own
# browser revision at image build time.
FROM mcr.microsoft.com/playwright:v1.55.0-noble

ARG PLAYWRIGHT_CLI_VERSION=0.1.17

# Full ffmpeg for stitching/transcoding the WebM captures to MP4.
RUN apt-get update \
    && apt-get install -y --no-install-recommends ffmpeg \
    && rm -rf /var/lib/apt/lists/*

# Agent-facing browser CLI + the chrome-for-testing build it drives
# (`playwright-cli open --browser chromium` targets chrome-for-testing,
# which is NOT part of the base image's bundled browsers).
RUN npm install -g "@playwright/cli@${PLAYWRIGHT_CLI_VERSION}" \
    && playwright-cli install-browser chrome-for-testing \
    && npm cache clean --force

# Session output (video, snapshots, final MP4) is written here; the host
# bind-mounts the per-session evidence directory onto this path.
WORKDIR /evidence

CMD ["sleep", "infinity"]
