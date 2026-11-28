# 0001. Give Claude Code its tokens through `secret`, not shell exports

**Status:** Accepted
**Date:** 2026-10-23
**Pull request:** [#3](https://github.com/EmadMokhtar/dotfiles/pull/3)
**Backfilled:** 2026-11-28

## Context

`OPENAI_API_KEY`, `ANTHROPIC_API_KEY` and `CLAUDE_CODE_OAUTH_TOKEN` were exported in plain
text from the local `zshrc`. They were never committed, but every program started from a
shell got them. The Claude desktop app copies the exported variables of the login shell, so
every app session got them too.

The `secret` command (PR #2, see the
[secrets design](../superpowers/specs/2026-10-11-secrets-design.md)) already gave a secret
to one process only, when that process starts.

## Decision

We keep the three values in the macOS login keychain (`secret set NAME`). They are listed in
`secrets.map` as `keychain` sources. The `claude` shell function in `zsh/tools.zsh` runs
`secret run --optional GITHUB_PERSONAL_ACCESS_TOKEN CLAUDE_CODE_OAUTH_TOKEN -- claude`. It
does not pass `ANTHROPIC_API_KEY`. The desktop app is started with `secret open Claude`. It
signs in with its own account, so it gets only the GitHub token.

## Alternatives considered

- **Keep the exports in `zshrc`.** Rejected: every program and every app session gets the
  values.
- **Also pass `ANTHROPIC_API_KEY` to `claude`.** Rejected: Claude Code uses that key before
  the OAuth token, so usage would be billed to the API account and not to the subscription.
- **Make the tokens required (no `--optional`).** Rejected: `claude` would not start at all
  when a token cannot be read.

## Consequences

- No Claude or OpenAI token is in the environment of other programs.
- On a new machine, each name needs `secret set NAME` once.
- When a token cannot be read, `claude` still starts, without that token.
- The desktop app has the GitHub token only when it is started with `secret open Claude`.
  Started from the Dock, it has none.
- `OPENAI_API_KEY` is stored, but no wrapper passes it. A tool that needs it must be started
  with `secret run OPENAI_API_KEY -- <tool>`.
- The README warns not to export a secret in `zshrc` again.
