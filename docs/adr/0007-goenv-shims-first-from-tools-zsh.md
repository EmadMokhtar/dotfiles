# 0007. Put the goenv shims first on PATH from `tools.zsh`

**Status:** Accepted
**Date:** 2026-11-28
**Pull request:** [#11](https://github.com/EmadMokhtar/dotfiles/pull/11)
**Backfilled:** 2026-11-28

## Context

Homebrew installs its own `go` in `/opt/homebrew/bin`, because `golangci-lint` depends on
it. So that `go` cannot be removed.

goenv runs Go through shims (small scripts in `~/.goenv/shims` that start the Go version
picked for the current folder). By default goenv adds the shims to the **end** of PATH. The
Homebrew `go` was found first, and goenv printed a warning in every new shell:

```
goenv: WARNING: System 'go' found at /opt/homebrew/bin/go
goenv: Since your shims are at the end of PATH, system 'go' will be used instead of goenv-managed versions.
```

`goenv init` changes PATH only when the shims are not on it yet. A shell started from another
shell, or a tmux pane, gets the parent's PATH. `zprofile` (`brew shellenv`) can put
`/opt/homebrew/bin` before the shims, and then `goenv init` does nothing.

## Decision

`zsh/tools.zsh` exports `GOENV_PATH_ORDER=front` before `goenv init -`. After init, it
removes the shims from PATH and adds them again at the start.

## Alternatives considered

- **Set the order in `~/.goenvrc`, as goenv suggests.** Rejected: that file is outside the
  repo, so a new machine shows the warning again.
- **Remove the Homebrew `go`.** Rejected: `golangci-lint` needs it.
- **Only set `GOENV_PATH_ORDER=front`.** Rejected: `goenv init` does nothing when the shims
  are already on PATH, so in a nested shell the Homebrew `go` can still win.

## Consequences

- The goenv `go` is found first in every shell, nested shells included. goenv prints no
  warning.
- `GOENV_PATH_ORDER` is exported, so child processes see it too. goenv reads it only during
  `goenv init`.
- The tests use a fake `goenv` and run with `env -u GOENV_PATH_ORDER -u GOROOT -u GOPATH`, so
  values from the test shell (for example from `~/.goenvrc`) do not hide what `tools.zsh`
  does.

The same pull request added `cask "font-ubuntu"` to the Brewfile (the UI font in
`editors/zed/settings.json`). That is not a decision.
