# Project

## Purpose

A macOS menu bar app and desktop widget that shows how much of each AI coding assistant's usage limits is used, and warns before a limit runs out: before Judgment Day.

## Intended user

The project owner is the initial user. The app is public on GitHub and should also work for other developers with a different mix of GitHub Copilot, Claude, and ChatGPT subscriptions. Personal accounts, plans, or paths must not be hardcoded.

## Product principles

1. **A glance is enough:** the menu bar and the widget answer “can I keep working?” without opening anything.
2. **Never show a guess as a fact:** estimated usage, an idle window, or stale data is shown as such.
3. **Every detail shown should serve a clear purpose.**
4. **Use icons consistently across the app:** the same concept or state uses the same icon wherever it appears.
5. **Credentials stay with their owner:** IllBeBack never reads or stores the credentials of Claude Code or Codex, and the GitHub session only goes to github.com (see the [README's privacy section](../README.md#privacy)).
6. **Use no tokens or credits to measure usage.**
7. **Never lose the recorded history:** a failed read or a format change must not erase `state.json`. Not yet true: see [Phase 3](ROADMAP.md#phase-3--safe-state-file).

The principles do not authorize additional scope.

## Goal and constraints

- Runs on macOS 14 (Sonoma) or later, on the owner's Mac, installed from source or from a GitHub release.
- No server, account, or telemetry of its own: data comes from the providers and stays on the Mac.
- When a provider's interface changes, the app shows a clear message, not wrong numbers.

See the [roadmap](ROADMAP.md) and the [decisions](DECISIONS.md).
