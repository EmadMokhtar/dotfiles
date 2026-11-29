# Decision records

Each page here records one decision: what was decided, when, why, and what it cost. The
decisions from the first two pull requests (bootstrap and `secret`) are in the
[design specifications](../superpowers/specs/).

An accepted record is history, so it is never edited. To change a decision, write a new
record and mark the old one *Superseded*.

To add one, copy `template.md` and take the next number.

## Backfilled records

Records 0001–0007 were written on 2026-11-28, after their pull requests were merged. They
are built from the pull request descriptions, the code review notes and the merged code.
Where a pull request did not write down a reason, the record says so instead of guessing. A
reason marked *(Inferred: …)* is not in the pull request; it was added when the record was
written.

Pull requests with no design choice have no record: #7 is folded into 0002, and #10
(remove a dead tap and a disabled cask) is a plain fix.

| | Record | Pull request | Decided |
| --- | --- | --- | --- |
| 0001 | [Give Claude Code its tokens through `secret`, not shell exports](0001-claude-tokens-through-secret.md) | #3 | 2026-10-23 |
| 0002 | [Queue a code review after every `gh pr create`](0002-queue-code-review-after-pr-create.md) | #4, #7 | 2026-10-23 |
| 0003 | [Use the oh-my-zsh `gh` plugin instead of `github`](0003-oh-my-zsh-gh-plugin.md) | #5 | 2026-10-23 |
| 0004 | [Run every Claude subagent on Sonnet](0004-claude-subagents-on-sonnet.md) | #6 | 2026-10-23 |
| 0005 | [Merge Claude Code settings into the live file instead of linking it](0005-merge-claude-settings-into-live-file.md) | #8 | 2026-10-23 |
| 0006 | [Make detailed `brew bundle` output opt-in with `--verbose`](0006-opt-in-verbose-brew-bundle.md) | #9 | 2026-11-28 |
| 0007 | [Put the goenv shims first on PATH from `tools.zsh`](0007-goenv-shims-first-from-tools-zsh.md) | #11 | 2026-11-28 |
