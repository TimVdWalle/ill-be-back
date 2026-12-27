# Status

## Current state

The app shows the limits of GitHub Copilot, Claude, and ChatGPT in the menu bar, a panel, a desktop widget, and a history window, as the [README](../README.md) describes; its [architecture](../README.md#architecture) lists where the code is. [Phase 0.1 — AI working rules](ROADMAP.md#phase-01--ai-working-rules) adds the working rules, the commit hook, `bin/check`, and CI checks. [Phase 0.2 — Cleanup from the first review](ROADMAP.md#phase-02--cleanup-from-the-first-review) builds on it: the app and the widget share the outlook logic in the kit, errors from `claude` and `codex` show their cause, and windows shorter than an hour are named correctly.

`bin/check` runs 48 tests, reports the kit's coverage (not yet enforced), and builds the app; [REVIEWS.md](REVIEWS.md) has its run time.

## Working notes

1. `claude -p /usage` and `codex app-server` answer without using tokens, so they are safe to run while investigating.

## Next step

The owner checks the Phase 0.2 build on their Mac. Then both phases close with their PRs, Phase 0.1 first.
