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

- **Pacing**: the recording is real-time — every action lands exactly
  when you send it. Deliberate pauses are what make it human: `sleep 1`
  on the host after navigation, ~2s lingering on the final result of
  each chapter. `type` is slowed to 80 ms/char so keystrokes are
  visible; don't speed it up for short strings.
- **Cursor**: move the mouse in 2–3 steps toward a target instead of
  teleporting — the glide is what makes the video feel like a person.
- **Chapters**: one `chapter "N. <imperative>"` per beat, before
  performing it. The card flashes on screen for ~2s and ends up in the
  recording. Number them — reviewers reference "chapter 3" in comments.
- **Never act blind**: `screenshot` after every navigation or
  scene-changing click, view the PNG, then act. Positions and element
  locations from an old frame are stale the moment the layout changes —
  re-screenshot instead of blind-retrying a missed click.

## What not to record

- Secrets, tokens, real user data, internal hostnames that shouldn't be
  in a sharable video. Seed demo data instead.
- Anything outside the container's desktop (it can't see your screen —
  by design).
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
