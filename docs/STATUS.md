# Status

## Current state

The app shows the limits of GitHub Copilot, Claude, and ChatGPT in the menu bar, a panel, a desktop widget, and a history window, as the [README](../README.md) describes; its [architecture](../README.md#architecture) lists where the code is. [Phase 0.1 — AI working rules](ROADMAP.md#phase-01--ai-working-rules) is in its review: it adds the working rules, the commit hook, `bin/check`, and CI checks.

`bin/check` runs 42 tests, reports the kit's coverage (82% of lines, not yet enforced), and builds the app; [REVIEWS.md](REVIEWS.md) has its run time.

## Working notes

1. `claude -p /usage` and `codex app-server` answer without using tokens, so they are safe to run while investigating.

## Next step

Close Phase 0.1 with its PR. Then [Phase 0.2 — Cleanup from the first review](ROADMAP.md#phase-02--cleanup-from-the-first-review), on its own branch.
