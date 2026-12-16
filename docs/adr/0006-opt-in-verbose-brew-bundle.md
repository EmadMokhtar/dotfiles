# 0006. Make detailed `brew bundle` output opt-in with `--verbose`

**Status:** Accepted
**Date:** 2026-11-28
**Pull request:** [#9](https://github.com/EmadMokhtar/dotfiles/pull/9)
**Backfilled:** 2026-11-28

## Context

`brew bundle` prints `Installing <name>` for every package at the start. Then it installs all
of them in one hidden batch (`brew install --adopt <all packages>`). On a new Mac the screen
stayed on `Installing zoom` for more than 30 minutes while downloads were still running. The
run looked frozen.

`lib/steps.sh` is sourced by `bootstrap.sh` and gets no arguments of its own.

## Decision

`./bootstrap.sh --verbose` sets and exports `BREW_VERBOSE=1`. `step_brew_bundle` reads it
and adds `--verbose` to each `brew bundle` call, for `Brewfile` and for `Brewfile.extra`. It
is off by default: `bootstrap.sh` sets `BREW_VERBOSE=0` before it reads the flags.

## Alternatives considered

- **Always pass `--verbose`.** Not chosen: the pull request keeps the default command line
  unchanged, so only a run that asks for it behaves differently.
- **Name the variable `VERBOSE`.** Rejected: it is a common name. A value that another tool
  sets in the shell would turn it on.
- **Read the flag in `lib/steps.sh`.** Rejected: the file is sourced and gets no arguments.

## Consequences

- The default run is unchanged.
- With `--verbose`, each download and install shows as it happens.
- macOS ships bash 3.2. Under `set -u` (treat an unset variable as an error), bash 3.2 also
  treats an empty array as unset. Bootstrap does not set `-u`, but the PR #9 dry run did.
  The code uses the `${verbose_flag[@]+"${verbose_flag[@]}"}` form, so it keeps working if
  a caller turns `-u` on.
