# 0005. Merge Claude Code settings into the live file instead of linking it

**Status:** Accepted
**Date:** 2026-10-23
**Pull request:** [#8](https://github.com/EmadMokhtar/dotfiles/pull/8)
**Backfilled:** 2026-11-28

## Context

The [bootstrap design](../superpowers/specs/2026-09-17-dotfiles-bootstrap-design.md) linked
`claude/settings.json` to `~/.claude/settings.json` with a symlink, like every file in
`links.txt`.

Two tools rewrite the live file. They write a new file and rename it over the old one:

- the StreamDeck plugin `claude-approver`, on every start (`mergeHooks()`, then
  `renameSync(tmp, SETTINGS_FILE)`);
- iTerm2's `cc-status` integration.

A rename replaces the symlink with a regular file. After that, the live file drifted, and
changes in the repo stopped reaching Claude Code. The hooks these tools add hold machine
paths (the home directory, StreamDeck's bundled `NodeJS/20.20.2`), which do not belong in a
shared repo. Commands such as `/model` also write to the live file.

## Decision

We stop linking the file. `claude/settings.json` holds only the portable settings. A new
bootstrap step, `step_claude_settings`, merges it into the live file with a three-way merge
(`lib/claude-settings-merge.jq`). A three-way merge compares two versions with the common
version they both started from, to see which side changed what. Here the three versions are
the live file, the repo file, and the repo file applied last time, saved in
`~/.claude/.dotfiles-settings-base.json`.

- Keys only the live file has (for example a tool's hooks) stay.
- A value changed locally stays. An unchanged value gets the repo's new value.
- A value removed from the repo is removed from the live file, unless it was changed locally.
- A hook group's identity is its matcher and commands. `~/`, `$HOME/` and `${HOME}/` count as
  the home path.
- With no saved base (first run), the repo wins for values both files set.

The step backs up the old content to `~/.dotfiles-backup/<time>/`, writes a temp file, and
renames it over the live file.

## Alternatives considered

- **Keep the symlink.** Rejected: the two tools replace it, so it does not survive.
- **Copy the repo file over the live file on each run.** *(Inferred: it would remove the
  tools' hooks and every local change, such as a model picked with `/model`. The pull
  request keeps both, but does not name this option.)*
- **Two-way merge (live file and repo file only).** *(Inferred: without the saved base, it
  cannot tell "deleted locally" from "new in the repo", or "changed locally" from "changed in
  the repo". The pull request does not name this option.)*
- **Commit the tools' hooks to the repo.** Rejected: they hold machine paths and versions.
- **A dotfile manager such as chezmoi.** Not chosen: the bootstrap design uses plain `bash`
  and symlinks, with no stow or chezmoi.

## Consequences

- Tool hooks and local changes survive bootstrap. Repo changes still reach every machine.
- A repo change reaches the live file only when bootstrap runs, not at once as with a
  symlink.
- A change made only in the live file does not go back to the repo. It must be copied into
  `claude/settings.json` by hand.
- Bootstrap needs `jq`. It was added to the Brewfile.
- On a machine still on the old symlink, the iTerm2 `cc-status` hooks disappear. Turning on
  iTerm2's Claude Code integration again adds them back.
- The step reads the live file, merges, then renames a new file over it. A tool that writes
  the file in that short window loses its write until its next start.
- A `jq` merge program (`lib/claude-settings-merge.jq`) and its tests
  (`tests/claude-settings.bats`) to maintain.
