# syntax=docker/dockerfile:1
#
# pr-review-evidence container.
#
# A real X11 desktop (Xvfb + openbox) with Chromium, xdotool, and ffmpeg.
# The agent drives the desktop with the same primitives Anthropic's
# computer-use demo uses (screenshot → mouse/keyboard → screenshot) and
# ffmpeg records the whole framebuffer, so the video shows the real
# cursor moving, real typing, and ANY app — not just a browser.
#
# The base image is used ONLY for its preinstalled Chromium and system
# libraries — nothing here drives Playwright; input is 100% xdotool.
#
# Optional live viewing: noVNC on :6080 lets a human watch the agent
# work from their browser; the desktop never touches the host screen.
FROM mcr.microsoft.com/playwright:v1.55.0-noble

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       ffmpeg \
       xvfb \
       openbox \
       x11vnc \
       novnc \
       websockify \
       xdotool \
       scrot \
       x11-utils \
       xterm \
       zenity \
    && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Session output bind-mounted here by evidence-start.sh.
WORKDIR /evidence

# 5900 = VNC, 6080 = noVNC web (live watch, optional).
EXPOSE 5900 6080

CMD ["entrypoint.sh"]
