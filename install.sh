#!/usr/bin/env bash
# install.sh — install the pr-review-evidence skill into agent harnesses
# via symlinks (one canonical copy lives in this repo; updates flow
# automatically on git pull).
#
# Usage:
#   ./install.sh             # project scope: .claude/skills + .agents/skills (CWD)
#   ./install.sh --global    # user scope: all known user-level skill dirs —
#                            # available in EVERY repo, like the notify skill
#   ./install.sh --dir PATH  # install into PATH's project scope
#
# Claude Code reads .claude/skills/ (or ~/.claude/skills/). Codex, Kimi
# Code, Gemini CLI, Cursor, Amp and OpenCode all read .agents/skills/
# (or the user-level equivalent); some Codex versions use ~/.codex/skills
# and Kimi also reads ~/.kimi-code/skills — --global links all of them.
# All harnesses follow symlinks.
#
# Cross-harness alternative: npx skills add lucastononro/pr-review-evidence

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SKILL_NAME="pr-review-evidence"
SKILL_SRC="$REPO_ROOT/skills/$SKILL_NAME"

scope="project"
target_root="$PWD"
while [ $# -gt 0 ]; do
  case "$1" in
    --global|-g) scope="global"; shift ;;
    --dir) target_root="${2:?--dir needs a path}"; shift 2 ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "install: unknown argument '$1'" >&2; exit 2 ;;
  esac
done

link_into() { # $1 = parent skills dir
  local parent="$1"
  mkdir -p "$parent"
  ln -sfn "$SKILL_SRC" "$parent/$SKILL_NAME"
  echo "installed: $parent/$SKILL_NAME -> $SKILL_SRC"
}

if [ "$scope" = "global" ]; then
  link_into "$HOME/.claude/skills"      # Claude Code (user scope)
  link_into "$HOME/.agents/skills"      # Codex, Kimi Code, Gemini, Cursor, Amp, OpenCode (user scope)
  link_into "$HOME/.codex/skills"       # Codex (legacy/alternate user scope)
  link_into "$HOME/.kimi-code/skills"   # Kimi Code (native user scope)
else
  link_into "$target_root/.claude/skills"   # Claude Code (project scope)
  link_into "$target_root/.agents/skills"   # Codex, Kimi Code, Gemini, Cursor, Amp, OpenCode
fi

echo "done. Restart the agent session if the skill doesn't show up."
