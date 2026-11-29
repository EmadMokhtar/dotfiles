# 0003. Use the oh-my-zsh `gh` plugin instead of `github`

**Status:** Accepted
**Date:** 2026-10-23
**Pull request:** [#5](https://github.com/EmadMokhtar/dotfiles/pull/5)
**Backfilled:** 2026-11-28

## Context

`zsh/zshrc` loaded the oh-my-zsh `github` plugin. That plugin is deprecated. Its README says
it supports the legacy `hub` CLI, not the current GitHub CLI. This setup installs `gh` from
the Brewfile and does not install `hub`.

## Decision

We load the oh-my-zsh `gh` plugin in place of `github`. It adds completion for `gh`. In
`plugins=(...)`, `gh` is now first and `git` is third. The order does not change behaviour
here.

## Alternatives considered

- **Keep `github`.** Rejected: it is deprecated and targets `hub`, which is not installed.
- **No plugin.** Rejected: `gh` would have no completion in the shell. The pull request did
  not compare the plugin with loading `gh completion -s zsh` by hand.

## Consequences

- `gh <Tab>` completes commands and flags.
- The plugin does nothing useful on a machine without `gh`. The Brewfile installs it.
