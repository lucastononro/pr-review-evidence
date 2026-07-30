# Examples

Self-contained demo apps used to dogfood the `pr-review-evidence` skill.
Each is a single static page — serve the repo root (`python3 -m http.server`)
and open `examples/<name>/index.html`.

1. **`demo-webpage/`** — greeting card: type a name, render a card at
   runtime, counter increments. (Added in PR #1; Reset button in PR #5.)
2. **`launch-checklist/`** — launch checklist: add tasks, check them off,
   progress bar fills. (Added in PR #9.)
