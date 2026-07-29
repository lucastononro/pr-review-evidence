# Recording playbook — how to capture evidence a reviewer actually watches

A reviewer gives you about a minute. The video's job is to prove one
thing: **the change in this PR works at runtime.** Everything else is
noise. Aim for 20–90 seconds, 3–7 chapters.

## Planning the beats

Before touching the browser, write the beats down. Each beat = one
chapter card + one visible outcome:

1. **Context** (optional, 1 beat): the screen before the change matters —
   e.g. an empty dashboard, the old behavior, the login page.
2. **The change** (2–4 beats): perform the exact user journey the PR
   alters. If the PR fixes a bug, reproduce the *fixed* behavior at the
   exact spot that was broken.
3. **The result** (1 beat): linger on the end state long enough to read
   it — the created record, the success toast, the updated value.

Bad plans: clicking through unrelated pages, re-testing the whole app,
demonstrating your own test scaffolding.

## Mechanics that make it watchable

- **Size**: start the video at `--size=1280x720`. Smaller is unreadable
  in a PR comment; bigger wastes bytes.
- **Pacing**: playwright-cli's capture is screencast-based and
  compresses idle time — fast scripted actions look teleport-fast. Add
  deliberate pauses so humans can follow:

  ```bash
  evidence-exec.sh eval '() => new Promise(r => setTimeout(r, 1200))'
  ```

  ~1s after navigation, ~1.5s on the final result of each chapter.
- **Chapters**: one `video-chapter "N. <imperative>"` per beat, before
  performing it. Number them — reviewers reference "chapter 3" in
  comments.
- **Element refs**: always `snapshot` after navigation before clicking;
  refs (`e5`, `e12`) are only valid for the latest snapshot. If a click
  fails, re-snapshot — do not blind-retry.
- **Forms**: prefer `fill` over `type` (instant + reliable), then a
  pause so the filled state is visible.

## What not to record

- Secrets, tokens, real user data, internal hostnames that shouldn't be
  in a sharable video. Seed demo data instead.
- Your terminal, editor, or anything outside the browser (the container
  can't see them anyway — by design).
- Loading spinners and deploy waits: navigate, wait for content, then
  start the chapter.
- Broken first takes: clean and re-record rather than shipping a video
  with a visible stumble at 0:05.

## Checklist before finalize

- [ ] Video starts on a stable, loaded page (not about:blank).
- [ ] Every beat has a chapter card.
- [ ] The changed behavior is unmistakably visible, not implied.
- [ ] No secrets on screen at any point.
- [ ] `evidence-finalize.sh` reports a plausible duration (not <2s).
