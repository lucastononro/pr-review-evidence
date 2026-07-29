# AGENTS.md

This repo is a cross-harness Agent Skill. The canonical skill lives at
`skills/pr-review-evidence/SKILL.md` — read that first; it contains the
full recording workflow.

When asked to record PR evidence in *any* repo where this skill is
installed, follow `skills/pr-review-evidence/SKILL.md` (invoke scripts
via the installed symlink path, e.g. `.agents/skills/pr-review-evidence/scripts/`
or `.claude/skills/pr-review-evidence/scripts/`).

Conventions for working on this repo:

- Keep `SKILL.md` frontmatter spec-strict (agentskills.io): only `name`,
  `description`, `compatibility`, `metadata`. No harness-specific keys.
- Scripts are portable bash + Docker only; no host-side dependencies
  beyond git/gh (both optional, degrade gracefully).
- The output contract (`evidence/<session>/` layout + `manifest.json`
  schema `pr-review-evidence/1`) is stable by design — it is the entire
  integration surface for any bring-your-own publishing step. Extend
  additively only.
