# IllBeBack

A macOS menu bar app and desktop widget that monitors the usage limits of GitHub Copilot, Claude and ChatGPT (Codex), and forecasts whether they last until they reset. See [PROJECT.md](docs/PROJECT.md) for the purpose and principles, and the [README](README.md) for the behavior and how the forecast works.

## Communication

- Discuss the project with the owner in English. All interface copy is in English too.
- Lead with the main point. Keep answers brief and clear: short sentences, clear labels, concrete examples; no preamble, no restating what the owner said, no surveys of options you won't pursue. Aim for about 5 lines and stay below 10 unless the owner asks for more or a decision truly needs it.
- Bring one decision or result per reply. Don't list proposals for later steps in advance; raise each when it is next. Leave out background the owner did not ask for.
- Before sending, check the answer against these rules.
- Name features, phases, and branches for what the user can do or see (for example, “idle 5-hour windows”).
- Never use internal codes alone, such as decision numbers (“D007”): say what the thing is about, such as “the shared state file decision”.
- When the owner must choose or judge a design, show it: open the mockups or screenshots, side by side where options compare. Never ask for a design choice in text alone.
- Refer to a pull request by what it changes, such as “the CI checks PR”, never by its number alone; add the number only as a link.
- Number every list you give the owner (1, 2, 3, …) so each item is easy to refer to.
- In reviews and analyses, put ✅ or ❌ on each individual assessed item, including subitems—not just a heading covering a list. Use ✅ for verified passes or strengths and ❌ for failures or blockers. Label pending approval, unverified items, and optional suggestions separately without pass/fail icons; a checkmark never means owner approval.
- Ask one question at a time; presenting multiple points is fine. Make the next action explicit.
- Give a recommendation and brief reason; include alternatives when meaningful tradeoffs exist.
- Distinguish proposals, agreements, completed work, and optional suggestions. Silence is not approval.

## Working together

- At session start, read `docs/PROJECT.md` and `docs/STATUS.md`, inspect Git status, load the `parallel-chats` skill and read the chat board, then read task-relevant documents and load relevant skills.
- Guide structured, professional work: one agreed task or decision at a time in each chat.
- Ask before decisions with meaningful consequences: expanding scope, or significant behavior, design, technology, or dependency choices. Handle routine details, straightforward fixes, and low-impact choices yourself. Stop and discuss when repeated attempts fail.
- Before implementing, discuss current and potential future features and agree on a simple approach that meets product needs without speculative complexity or promises of universal future-proofing.
- Evaluate feature proposals against the product principles in `docs/PROJECT.md`; changes to those principles require explicit agreement.
- Propose worthwhile extra work before doing it: say what it costs, what it brings, and the risk of postponing it.
- Never overwrite, revert, or discard unrelated owner work.
- The owner installs system software. Check what is present first; give one manual step at a time and prefer Homebrew where suitable.
- To save the owner waiting, ask the decisions a task needs at its start, then work as far as possible before the next check-in.

## Parallel chats

- The owner runs several chats at once, each on its own task, folder (Git worktree), and branch. Follow the [parallel-chats skill](.opencode/skills/parallel-chats/SKILL.md): claim files on the chat board before editing, act only in your own folder, and never change a file another chat has claimed or changed; stop and let the owner decide.

## Quality and testing

- Start UI design from established macOS practice (Apple Human Interface Guidelines for menu bar extras, widgets, and settings; standard SwiftUI controls); propose a custom pattern only with a stated reason. Keep interface copy short.
- Leave the code clean in every PR, so no separate cleanup round is needed: remove code and tests the change made unneeded; use standard SwiftUI views before custom ones; give each file one job.
- Keep logic that can be tested in `Packages/IllBeBackKit`; the app and widget only fetch, store, and display.
- Delegate mechanical quality checks to tools; use AI for judgment and fixes. Validate inputs, protect personal data (see the README's privacy section), and keep secrets out of Git.
- Require 100% line and region coverage for every source file in `Packages/IllBeBackKit` (Swift reports no branch coverage). Until the [coverage phase](docs/ROADMAP.md#phase-2--full-kit-coverage) reaches it, `bin/check` reports gaps without failing. Test observable behavior, not implementation; tests must survive behavior-preserving refactors.
- For coverage gaps, decide whether intentional behavior needs a test or unnecessary code should be simplified; ask if unclear. Never add meaningless tests or hide gaps.
- Run `bin/check` before each commit; all checks must pass. If one fails or cannot run, fix it or ask before committing. Warn the owner when `bin/check` takes more than about three minutes. Never skip, weaken, or suppress checks without approval.
- Report what changed, checks actually run and their results, and remaining issues. Never claim an unrun check passed.
- CI runs `bin/check` on every PR, with the extra scans the [README](README.md#checks) lists. While developing, run focused checks such as `swift test --package-path Packages/IllBeBackKit --filter SessionPaceTests`.
- Verify every visible change: install it with `make install`, then ask the owner to check it on their Mac. Never ask permission to install: installing is how the owner checks, and their check is the acceptance.
- `project.yml` is the source of truth for the Xcode project; never edit `IllBeBack.xcodeproj`. `make build` regenerates it.

## Git and phase reviews

- Own the routine Git workflow and keep history clean. All changes, including documentation and fixes, reach `main` through PRs; never commit directly to `main`.
- Agree on phase scope, intended outcome, and completion criteria, then use a focused branch for each task, named for the phase and its actual scope, such as `phase/1-idle-5-hour-windows`; a phase may span several task PRs. Suggest splitting unwieldy phases.
- Keep the number of PRs per phase low. Small updates, such as doc corrections, rule tweaks, or a follow-up decision, join a related open branch or the phase's review PR instead of getting their own PR.
- Automatically commit completed, verified tasks at meaningful boundaries—not every edit or reply. Review the staged diff; one coherent change per commit, with no unrelated or temporary files, WIP, or fixup chains.

### Closing a phase — in order

Apply these steps to every branch that becomes a PR, including review, cleanup, and documentation branches; the phase is done when its last PR merges.

1. Review scope and completion criteria, required checks, the full diff and history, and affected docs. Resolve blockers or explicitly agree on deferrals; summarize results. For a phase, also run the project review in the [phase-review skill](.opencode/skills/phase-review/SKILL.md). Both owner and agent must agree the phase is done before history cleanup begins.
2. Only then squash and regroup local phase commits: fold follow-up fixes, tests, and related docs into their logical change; keep independent concerns separate. Preserve the final file tree, validate each resulting commit, and verify a clean working tree and unchanged base branch. Keep handoff docs accurate. Ask separately before rewriting published or owner-authored history.
3. After cleanup, ask permission to push the branch and create its PR, and report the cleanup: the commits before and after, and how they were grouped. Never ask before step 2 is done. Create no PR, including drafts, before approval. Ask before other important GitHub actions as well.
4. Create a PR targeting `main` with the correct phase in its title and description, linked to `docs/ROADMAP.md`. Then add the PR to its phase's PR list in `docs/ROADMAP.md` on the same branch. Use relevant existing labels and assign the owner, verifying their GitHub username.
5. Read the PR diff before writing or editing its title and description. Use this format every time:
   1. **Title:** `<emoji> <Verb> Phase <number> — <plain-language change>`. Say what changes, not just the phase topic or a list of tools. GitHub does not run the commit hook, so add the emoji yourself.
   2. **Description:** Start with a link to the phase in `docs/ROADMAP.md`. Follow with 3–5 numbered points. Name the file, component, or setting and say what changes or what it lets someone do. End with a **Tests:** block from the PR's CI run, one line each: the number of tests, the kit's total line coverage, and the full check run time in minutes, such as “42 tests”, “100% coverage”, “2.1 minutes”. Normally keep the description to 120 words.
   3. **Before publishing:** Check each claim against the diff. Use everyday words; explain any technical name that matters. Distinguish a documented plan from working code. Include validation or limitations only if they help the reader; don't repeat the title or list commits.
6. Never approve or merge a PR, enable auto-merge, or otherwise merge into `main` on the owner's behalf. The owner always reviews, approves, and merges.

### Commit messages

- Start authored messages with a supported, capitalized verb: Add, Clean, Configure, Correct, Deploy, Document, Downgrade, Experiment, Expand, Fix, Hotfix, Localize, Move, Optimize, Refactor, Remove, Revert, Secure, Style, Test, Update, Upgrade, or Tag.
- Consult `.githooks/prepare-commit-msg` for specialized aliases. Activate it using the [README setup command](README.md#git-hook-setup). Validate the verb yourself: the hook does not reject unsupported words.
- Use clear, concise messages. Let the hook add the emoji; no manual emoji prefixes or Conventional Commit prefixes such as `docs:` or `feat:`.

## Releasing

Only release when asked to, with `bin/release <major.minor.patch>` from a clean, pushed `main`, as the [README](README.md#releasing) describes. It takes a few minutes, so run it with a generous timeout.

If the workflow fails after the tag was pushed, fix the cause, then delete the tag locally and remotely (`git tag -d v<version>`, `git push origin :refs/tags/v<version>`) along with any release it created before running the script again.

## Document map

Paths are relative to the repository root.

| File | Read for | Update when |
| --- | --- | --- |
| `README.md` | Features and behavior, the forecast, privacy, installation, building, checks | User-facing behavior, setup, or commands change |
| `docs/PROJECT.md` | Purpose, users, principles, constraints; every session | Project-level agreements change |
| `docs/ROADMAP.md` | Phases, their scope, completion criteria, and status; the backlog | Plans, sequencing, or phase status change |
| `docs/DECISIONS.md` | Significant choices and reasons | A decision is agreed or superseded |
| `docs/STATUS.md` | Current state, where the code is, next step; every session | Just before each task's PR, on that task's branch |
| `docs/REVIEWS.md` | File sizes and check time at past phase reviews | Each phase review |
| Chat board: `$(git rev-parse --git-common-dir)/chat-board.md` (not in Git) | What other chats work on; see the [parallel-chats skill](.opencode/skills/parallel-chats/SKILL.md) | As that skill says |
| `.opencode/skills/<id>/SKILL.md` | Task-specific reusable workflows; load on demand | Experience reveals a useful workflow improvement |

## Documentation and skills

- Put directly affected docs in the same commit as related code and tests, not later cleanup. No edit is needed when nothing relevant changes; standalone documentation work may have its own commit.
- Keep each fact in one authoritative place; link rather than duplicate. Flag conflicting documents instead of silently choosing.
- Keep docs concise and separate ideas from agreed scope. Record choices needing future rationale: architecture, technology, data and privacy constraints, significant behavior, project-wide conventions, and intentional deferrals.
- Keep routine naming, helper extraction, formatting, fixes, and implementation of agreed behavior in code, tests, configuration, or commit messages—not separate decision entries.
- Add real on-demand skills only when useful repeatable workflows emerge. Improve them when experience warrants it; keep general rules here and avoid speculative skills.
- Review these instructions at phase reviews and when adding substantial guidance. If length, repetition, or task-specific detail makes them harder to use, consolidate or move detailed procedures into on-demand skills and project facts into their authoritative documents. Keep universal rules, permission boundaries, and the document map here.
