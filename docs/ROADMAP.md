# Roadmap

## Before the roadmap

1. The initial version: Copilot, Claude, and ChatGPT limits in the menu bar, the widget, and the history.
2. [The 5-hour limits, the usage panel, and the ChatGPT setup](https://github.com/TimVdWalle/ill-be-back/pull/1).

## Phase 0.1 — AI working rules

Status: in progress on `phase/0.1-ai-working-rules`.

Scope: take over the working rules, Git conventions, checks, and CI of the owner's other projects, adapted to this macOS app. No app changes.

Completion criteria:

1. `AGENTS.md`, the parallel-chats and phase-review skills, and the project docs in `docs/` describe how we work.
2. The commit hook adds emojis; `bin/check` runs every check locally and in CI, with a secret scan on PRs.
3. The owner agrees on the [product principles](PROJECT.md#product-principles) (done), the phases below (done), and the [README as the behavior description](DECISIONS.md#d002--the-readme-describes-the-behavior) (done).

PRs: [the AI working rules PR (#2)](https://github.com/TimVdWalle/ill-be-back/pull/2).

## Phase 0.2 — Cleanup from the first review

Status: in progress on `phase/0.2-review-cleanup`, which starts from the Phase 0.1 branch.

Scope: fix what the Phase 0.1 review found in the app, its tests, and the project setup, without changing what the app does:

1. Code: one place for the forecast, outlook, and warning texts used by the app and the widget, so the widget no longer picks a 5-hour window that has reset; error messages that show the real cause; a crash-safe way to talk to Codex; leftovers and outdated comments removed.
2. Tests: tests that check what their names say, shared test helpers, and tests for the 70%/90% colours and the reset labels.
3. Setup: a cleaner `project.yml` and `.gitignore`, the reason the app runs outside the sandbox written down, and build numbers that change per release.

An app icon needs a design choice, so it is not part of this phase.

PRs: [the cleanup PR (#3)](https://github.com/TimVdWalle/ill-be-back/pull/3).

## Phase 1 — Idle 5-hour windows

Status: agreed; not started.

Scope: a 5-hour window that has not started (0% used, no reset time from the provider) shows as idle, without a countdown that restarts on every refresh, and no longer stores a new period on every refresh. The README explains that a window starts at the first use.

## Phase 2 — Full kit coverage

Status: agreed; not started.

Scope: every `IllBeBackKit` source file reaches 100% line and region coverage, through behavior tests or by removing unneeded code; logic that can be tested moves from the app and widget into the kit. Then `bin/check` fails on any gap.

## Phase 3 — Safe state file

Status: agreed; not started.

Scope: a `state.json` that cannot be read is kept as a backup instead of being overwritten, and the file gets a format version.

## Backlog

Ideas without a phase; each needs agreement before it becomes one.

1. Show why a provider fails: the exit status and error output of `claude` and `codex`, instead of “not signed in”.
2. Refresh when the panel opens if the data is more than a few minutes old.
3. Notifications when a 5-hour limit resets after it ran out, and when a limit is expected to run out.
4. VoiceOver labels for the menu bar and the usage bars, and outlook symbols next to the colours.
5. A Swift formatter and stricter compiler warnings in `bin/check`.
6. Build numbers from CI, and a published SHA-256 checksum for each release.
7. Code signing and notarization, or a Homebrew cask.
