# 0002. Queue a code review after every `gh pr create`

**Status:** Accepted
**Date:** 2026-10-23
**Pull request:** [#4](https://github.com/EmadMokhtar/dotfiles/pull/4), match rule changed in
[#7](https://github.com/EmadMokhtar/dotfiles/pull/7)
**Backfilled:** 2026-11-28

## Context

Every pull request that Claude creates should get a code review at high effort, in a fresh
subagent (a helper agent that starts with none of the current conversation). A written rule
depends on Claude remembering it.

Before #4, the hook entry existed only in the live `~/.claude/settings.json` on this Mac. A
new machine would not get it. #4 committed the script and its entry in
`claude/settings.json` together.

## Decision

We use a `PostToolUse` hook for `Bash`: `claude/hooks/pr-code-review.sh`, registered in
`claude/settings.json` with a 10-second timeout. It acts only when the command looks like it
runs `gh pr create` **and** the output holds a pull request URL, so a failed create does
nothing. It adds a note to Claude's context that asks for `/code-review high` on that URL in
a fresh subagent, and it shows a one-line notice. It never runs a review itself.

The match is broad (#7). Heredoc bodies (multi-line text given to a command between `<<TAG`
and a line that is only `TAG`) are dropped first. Then any line with the words `gh`, `pr`
and `create`, in that order, counts.

## Alternatives considered

- **A rule in `CLAUDE.md` only.** Rejected: nothing triggers it; it depends on Claude
  remembering.
- **A hook that runs the review itself.** Not chosen. The pull request says only that the
  hook never runs a review itself. *(Inferred: a review takes minutes and the hook has a
  10-second timeout, while the Claude session can already start a subagent.)*
- **Match the text `gh pr create` anywhere (first version, #4).** Rejected in #7: a
  `gh pr edit` whose heredoc body mentioned the command also printed a PR URL, so it queued a
  review of a PR that was not new.
- **Parse quotes and command starts strictly (first draft of #7).** Rejected: the code review
  found real creates it missed: wrapper commands, `bash -c`, `gh -R`, stray apostrophes,
  `if !`, `VAR=$( )`. A missed review is worse than a needless one.

## Consequences

- Every successful create queues a review, also on a new machine, because the hook is in the
  repo settings.
- The hook needs `jq`.
- A one-line quoted mention, such as `--body "next: gh pr create"`, together with a PR URL in
  the output, still queues a needless review. A test documents this.
- The hook reviews the last `/pull/N` URL in the output. If a command creates a PR and then
  prints another PR's URL, the wrong PR is reviewed.
- The hook only asks. Claude can still skip the review.
