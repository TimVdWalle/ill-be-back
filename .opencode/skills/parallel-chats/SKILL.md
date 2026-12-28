---
name: parallel-chats
description: Work alongside other chats in this project. Load at every session start; it covers the chat board, worktrees, the installed app, and the chat header shown to the owner.
---

# Parallel chats

The owner runs several chats at once, each on its own task. Chats coordinate through a shared board so none of them changes another chat's work unannounced.

## The chat board

- Location: `$(git rev-parse --git-common-dir)/chat-board.md`. It sits inside the shared Git folder, so every worktree sees the same file and it is never committed.
- Create it with the template below if it does not exist.
- Read it at session start, before claiming files, before editing a file not yet claimed, and before installing the app.
- Update your own row whenever your task, files, or state change. Never edit another chat's row; ask the owner instead.
- Remove your row when your PR is merged or your task is dropped. If a row looks stale (its branch is merged or its folder is gone), ask the owner before removing it.

Template:

```markdown
# Chat board

| Chat | Branch | Folder | Files it changes | State | Updated |
| --- | --- | --- | --- | --- | --- |

## Shared resources

| Resource | Held by | Since |
| --- | --- | --- |
| Installed app | — | — |
```

- **Chat:** the task in plain words, such as “Idle 5-hour windows”.
- **Files it changes:** paths or globs, such as `App/MenuPanel.swift`, `.github/`. Include shared docs such as `README.md` when you plan to change them.
- **State:** one of `planning`, `working`, `waiting for owner`, `ready for owner check`, `PR open`.
- **Updated:** date and time, such as `27 Dec 14:05`.

## Overlap

- Before editing a file, check whether another row claims it. Also check real changes: `git diff --stat main...<their-branch>` and, for their uncommitted work, `git -C <their-folder> status --short`.
- If another chat claims or has changed the file, stop and tell the owner with the clash line (see the chat header). The owner decides who goes first; do not edit around it.
- Shared building blocks such as `Packages/IllBeBackKit/Sources/IllBeBackKit/SharedState.swift`, `Shared/UsageStyle.swift`, `project.yml`, `README.md`, and `docs/DECISIONS.md` are likely to overlap. Claim them only when you really change them.

## Worktrees and branches

- One chat, one task, one folder, one branch. The original project folder counts as one chat's folder.
- Act only in your own folder. In another chat's folder, run only read-only commands such as `git status`, `git diff`, and `git log`; never edit, check out, restore, reset, stash, clean, or build there. Undoing another chat's files loses its work at once.
- Start every task from `main`. A task that needs another task's unmerged work starts from that task's branch instead, and its PR waits until that one merges. Check the board and `git log` for the latest work, give the base and the reason under **Starts from**, and ask the owner when unsure.
- Create the folder: `git worktree add ../ill-be-back-<task> -b <branch> <base>`. Each folder builds into its own `build/` directory.
- Each task gets its own PR to `main`, after the owner has accepted it on their Mac. A task that started from another task's branch opens its PR only after that branch has merged, after updating from `main`. Before asking the owner to merge, check that the PR's base is `main` (`gh pr view --json baseRefName`).
- Update `docs/STATUS.md` only on your own branch, just before its PR and after updating from `main`, so chats do not conflict over it.
- After the merge, remove the worktree with `git worktree remove <folder>` once its working tree is clean; ask before forcing.

## When it cannot be done safely

Stop and report instead of forcing it when a step is too complex, could lose work in another folder, or needs a file another chat holds. Say what blocks it, what is at risk, and suggest a safer approach for now, such as waiting for the other chat, working in the same folder on separate files, or splitting the task.

## The installed app

- `/Applications` holds one build at a time, and every build reads and writes the same `~/Library/Application Support/IllBeBack/state.json`. Claim **Installed app** on the board before `make install`, and release it after the owner has checked. Tell the owner which chat's build is installed.
- If another chat holds it, take it over once the owner has finished checking that chat's build; otherwise wait and say so.
- A build that changes the format of `state.json` can make older builds lose the history. Back up the file before installing such a build, and say so on the board.

## Chat header

Start every reply with one bold header line naming this chat's task and branch, so the owner can tell chats apart:

```markdown
**🧭 Idle 5-hour windows** · on `phase/1-idle-5-hour-windows`
```

In the first reply of a session, follow it with a numbered list in plain words. Add **Starts from** only when the chat creates a branch:

```markdown
1. **Other chats:** CI checks is working. Nothing clashes with this chat.
2. **This chat changes:** how an unused 5-hour window is shown, and its tests.
3. **Starts from:** `main`.
```

When another chat claims or has changed a file this chat needs, add a warning line under the header in any reply, and explain it:

```markdown
⚠️ **Clash:** the CI chat is changing `bin/check`, which this chat needs.
```

End every reply with one line that names what happens next and who acts:

```text
➡️ Next: you check the menu bar on your Mac · I wait
```
