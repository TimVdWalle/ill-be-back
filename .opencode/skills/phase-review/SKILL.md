---
name: phase-review
description: Review and clean up the whole project in six file groups, so code, tests, and process files stay small and trustworthy as the project grows. Load at step 1 of closing a phase, or when the owner asks for a project review or cleanup.
---

# Phase review

The goal is a clean project whose files we can still trust. Files must not grow along with the project without a reason: every review first looks for what to delete, merge, or shorten, and only then for what to add.

## The six groups

| Group | Files |
| --- | --- |
| 1. Code | `Packages/IllBeBackKit/Sources/`, `App/`, `Widget/`, `Shared/` |
| 2. Tests | `Packages/IllBeBackKit/Tests/`, including the fixtures |
| 3. Tooling | `.github/`, `.githooks/`, `bin/`, `Makefile` |
| 4. AI rules | `AGENTS.md`, `CLAUDE.md` (a link to `AGENTS.md`), `.opencode/skills/` |
| 5. Project docs | `docs/` and `README.md` |
| 6. Project setup | `project.yml`, `Config/`, `Packages/IllBeBackKit/Package.swift`, `App/Assets.xcassets/`, `.gitignore` |

## Questions for every group

1. **Prune:** what can be deleted, merged, or shortened without losing meaning? Look for outdated, unused, superseded, and duplicated parts.
2. **Trust:** does every rule, fact, and comment match the code and how we actually work now?
3. **Wording:** can it be said shorter or clearer?
4. **Duplication:** is anything said or done in two places? Keep one and link to it.
5. **Cost:** does a rule, check, or step slow the work without making the result better?
6. **Gaps:** is a rule, check, or test missing? Propose one only with the concrete problem it prevents.

## Extra questions per group

1. **Code:** ugly or badly written parts; workarounds that exist only because best practice or a standard SwiftUI or AppKit component was skipped; leftovers from earlier changes; logic in the app or widget that belongs in the kit; logic duplicated between the app and the widget; files with more than one job; data safety (`state.json` decoding, migrations, atomic writes); error messages that hide the real cause; Swift concurrency warnings.
2. **Tests:** behavior described in the README without a test; tests that check how the code is built instead of what the user sees; tests that exist only for coverage; copied setup instead of shared helpers; fixtures that no longer match what Claude Code, Codex, or GitHub return; tests that depend on the machine's time zone or locale; suite time.
3. **Tooling:** every check that `AGENTS.md` promises runs, locally and in CI; nothing is set in two places; actions are pinned; the release workflow still builds what `make install` builds.
4. **AI rules:** conflicts between `AGENTS.md` and the skills; task-specific detail that belongs in a skill; rules nobody follows or that no longer apply; skills nobody uses.
5. **Project docs:** the docs match the app; `docs/STATUS.md` is current; each fact lives in one place; links work; routine choices recorded as decisions.
6. **Project setup:** unused frameworks, entitlements, or capabilities; the widget's sandbox exception still matches where the state file lives; version numbers; template or temporary leftovers.

## Size and speed

Measure at the start and compare with the last column in [docs/REVIEWS.md](../../../docs/REVIEWS.md):

```sh
for f in AGENTS.md .opencode/skills/*/SKILL.md README.md docs/*.md; do echo "$f $(wc -w < "$f")"; done
cat Packages/IllBeBackKit/Sources/IllBeBackKit/*.swift | wc -l
cat App/*.swift Widget/*.swift Shared/*.swift | wc -l
cat Packages/IllBeBackKit/Tests/IllBeBackKitTests/*.swift | wc -l
```

Also note the test count, the kit's line coverage, and the time of a full `bin/check` run.

1. ❌ when `AGENTS.md` or a skill grew without an agreed reason, or a doc grew more than the features it describes.
2. ❌ when the check run is clearly slower without new tests to explain it.
3. After the fixes, measure again and add a column to `docs/REVIEWS.md`. Keep only the last three reviews.

## Steps

1. Review on the phase's last open branch, so the fixes join its PR, as step 1 of "Closing a phase" in `AGENTS.md` expects. Only when every phase PR has merged, work in your own folder and branch from `main`, such as `review/cleanup-after-phase-3`. Claim the files on the chat board. Files another chat claims are reviewed read-only and fixed after its PR merges.
2. Run `bin/check` and the size measurement.
3. Start six read-only reviewers at the same time, one per group (`explore` subagents, very thorough). Give each its files, the six common questions, its extra questions, and the rules from `AGENTS.md` that apply. Ask for findings with `file:line`, ✅ or ❌ on each, pruning candidates first, no praise, and at most about 50 lines.
4. Check each ❌ yourself before reporting it; reviewers make mistakes.
5. Send the owner one summary: per group, ✅ or ❌ on each item, the size table against the last review, and a recommended order. Ask which fixes to make.
6. Fix the agreed items one by one. Changing agreed text, such as the product principles or a decision, needs the owner's explicit approval. Check visible changes on the owner's Mac as usual.
7. Measure again, update `docs/REVIEWS.md`, and close the branch with its PR, following "Closing a phase" in `AGENTS.md`. Keep one commit per group or concern.
