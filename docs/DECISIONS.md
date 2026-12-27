# Decisions

Record significant functional and technical decisions with a short reason.
Mark replaced decisions as superseded and link to their replacement.
Decisions marked **in place** were made before this file existed; they describe the code as it is and can be revisited.

## D001 — Repository documents and on-demand skills

Status: agreed.

Separate project context, planning, decisions, and handoff; use on-demand skills rather than loading all workflows into every session. The working rules come from the owner's other projects, adapted to a macOS app.

Reason: support structured work and let a new chat continue independently without loading all guidance at once.
The file map and maintenance rules live in [AGENTS.md](../AGENTS.md).

## D002 — The README describes the behavior

Status: agreed.

The [README](../README.md) is the single description of features and behavior, including the forecast. There is no separate features document; proposals live in the [roadmap's backlog](ROADMAP.md#backlog).

Reason: the README is what users read on GitHub; a second description would drift from it.

## D003 — Tool-enforced quality and full kit coverage

Status: agreed.

Use tool-enforced checks and behavior-focused tests, with full coverage of `IllBeBackKit`. The rules are in [AGENTS.md](../AGENTS.md#quality-and-testing).

Reason: refactor safely and spend AI review on judgment, not on checks tools can do. The app target holds only fetching and display, which needs no unit tests.

## D004 — PR-only main and phase review

Status: agreed.

All changes reach `main` through PRs, grouped in phases that end with a review; the owner merges. The steps are in [AGENTS.md](../AGENTS.md#git-and-phase-reviews).

Reason: deliberate review checkpoints and a clean, understandable history.

## D005 — Verb and emoji commit messages

Status: agreed. Replaces Conventional Commits (`feat:`, `docs:`), used until Phase 0.1.

Commit messages and PR titles start with a verb and its emoji, as [AGENTS.md](../AGENTS.md#commit-messages) describes.

Reason: the same convention as the owner's other projects, and messages that read as plain sentences.

## D006 — Swift, SwiftUI, and a testable kit

Status: in place.

A SwiftUI menu bar app and WidgetKit extension for macOS 14 or later, with all parsing, forecasting, and presentation logic in the `IllBeBackKit` Swift package. The Xcode project is generated from `project.yml` with XcodeGen.

Reason: native menu bar and widget support; the kit can be tested with `swift test` without Xcode.

## D007 — Read limits through the providers' own tools

Status: in place.

Copilot through the private entitlement endpoint with the GitHub web session; Claude through `claude -p /usage`; ChatGPT through `codex app-server`. Not through Anthropic's or OpenAI's admin APIs.

Reason: the [admin APIs do not cover subscriptions](../README.md#providers); the CLIs keep their own credentials and use no tokens.

## D008 — Shared state file outside the sandbox

Status: in place.

The sandboxed widget reads the app's state file through a read-only sandbox exception, as the [README](../README.md#architecture) describes.

Reason: an App Group needs a paid developer team, which ad-hoc signing does not have.

## D009 — Ad-hoc signing without notarization

Status: in place.

Builds and releases are ad-hoc signed and not notarized ([installation](../README.md#installation)).

Reason: the app is built without an Apple Developer account.

## D010 — Daily forecast for long periods, pace for short windows

Status: in place.

Weekly and monthly limits are forecast from the usage per working day; 5-hour windows extrapolate the usage since the window started. The method is in the [README](../README.md#how-the-forecast-works).

Reason: a short window resets too often for a daily rate.
