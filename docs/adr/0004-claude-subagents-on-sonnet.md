# 0004. Run every Claude subagent on Sonnet

**Status:** Accepted
**Date:** 2026-10-23
**Pull request:** [#6](https://github.com/EmadMokhtar/dotfiles/pull/6)
**Backfilled:** 2026-11-28

## Context

The live `~/.claude/settings.json` on this Mac already set `CLAUDE_CODE_SUBAGENT_MODEL` to
`sonnet`. The repo file did not, so a new machine would run subagents on a different model.

The pull request does not record why Sonnet was chosen. It describes the change as a local
setting that was waiting to be committed.

## Decision

We set `env.CLAUDE_CODE_SUBAGENT_MODEL` to `sonnet` in `claude/settings.json`. Every
subagent runs on Sonnet.

## Alternatives considered

- **Keep it only in the live file.** Rejected: a new machine would not get it.
- **Set `model:` in each agent definition.** Not discussed in the pull request. *(Inferred:
  it would cover only the agents whose definition this repo controls. Plugin agents and
  Agent calls choose their own model.)*

## Consequences

- The variable overrides per-agent models. A subagent runs on Sonnet even when its agent
  definition sets `model:` or an Agent call passes `model`. This is intended.
- A task that needs a stronger model in a subagent cannot get one without changing this
  setting.

The same pull request also fixed the `gh` assignee in `claude/CLAUDE.md`
(`--assignee EmadMokhtar`, not `@EmadMokhtar`). That is a bug fix, not a decision.
