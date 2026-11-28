#!/usr/bin/env bash
# Bootstrap steps, one function each. Requires lib/common.sh and lib/link.sh
# to be sourced first and DOTFILES_ROOT to point at the repository.
# Every function returns non-zero on failure and never exits the shell.

BREW_BIN="${BREW_BIN:-/opt/homebrew/bin/brew}"
INSTALL_EXTRA="${INSTALL_EXTRA:-0}"
# 1 = pass --verbose to brew bundle (set by ./bootstrap.sh --verbose).
BREW_VERBOSE="${BREW_VERBOSE:-0}"
HOMEBREW_INSTALLER="https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"
# Set to 0 in tests: bats itself runs without a tty on stdin.
BOOTSTRAP_REQUIRE_TTY="${BOOTSTRAP_REQUIRE_TTY:-1}"

# ---- 1. Xcode Command Line Tools (compilers and git needed by Homebrew) -----
step_xcode() {
  if xcode-select -p >/dev/null 2>&1; then
    log_skip "Xcode Command Line Tools installed"
    return 0
  fi
  run_cmd xcode-select --install || return 1
  [ "$DRY_RUN" = "1" ] && return 0
  log_info "Finish the Command Line Tools dialog; waiting for it..."
  until xcode-select -p >/dev/null 2>&1; do sleep 5; done
}

# ---- 2. Homebrew -------------------------------------------------------------
step_homebrew() {
  if [ -x "$BREW_BIN" ]; then
    log_skip "Homebrew installed at $BREW_BIN"
  elif [ "$DRY_RUN" = "1" ]; then
    printf '  [dry-run] install Homebrew from %s\n' "$HOMEBREW_INSTALLER"
    return 0
  else
    /bin/bash -c "$(curl -fsSL "$HOMEBREW_INSTALLER")" || return 1
  fi
  eval "$("$BREW_BIN" shellenv)"
}

# ---- 3. Packages and apps ----------------------------------------------------
step_brew_bundle() {
  local status=0 keepalive=""

  # Several casks (docker-desktop, microsoft-office, zoom, ...) call sudo to
  # install. Without a tty sudo cannot ask for a password, and for
  # docker-desktop specifically Homebrew had already removed the existing
  # app (--adopt) before sudo failed, destroying it. Refuse to run instead.
  if [ "$BOOTSTRAP_REQUIRE_TTY" = "1" ] && [ "$DRY_RUN" != "1" ] && [ ! -t 0 ]; then
    log_warn "brew bundle skipped: some casks need sudo and a terminal to ask for your password. Run ./bootstrap.sh from Terminal."
    return 1
  fi

  if [ "$DRY_RUN" != "1" ]; then
    # Ask for the password once up front and keep sudo alive for the whole
    # bundle run, so a cask that needs sudo never fails half-way (Homebrew's
    # --adopt removes the existing app before installing; a late sudo failure
    # would leave the app deleted).
    if ! sudo -v; then
      log_err "sudo authentication failed"
      return 1
    fi
    # Briefly enable job control so this background job gets its own process
    # group: without it, `sleep 60` (or `sudo -n true`) shares the caller's
    # process group, and killing just the subshell's own pid below would
    # orphan whichever of the two is currently running instead of stopping
    # it — leaving it alive for up to 60 more seconds.
    set -m
    ( while kill -0 "$$" 2>/dev/null; do sudo -n true 2>/dev/null; sleep 60; done ) >/dev/null 2>&1 &
    keepalive=$!
    set +m
  fi

  # Homebrew >= 6 ignores third-party taps until they are trusted. This is a
  # fallback for whatever the Brewfiles' own `trusted: true` did not cover
  # (e.g. an older Homebrew bundle DSL). Read taps from both Brewfiles so a
  # tap that only brew/Brewfile.extra declares still gets trusted.
  if brew trust --help >/dev/null 2>&1; then
    local tap
    local -a tap_files=("$DOTFILES_ROOT/brew/Brewfile")
    if [ "$INSTALL_EXTRA" = "1" ]; then
      tap_files+=("$DOTFILES_ROOT/brew/Brewfile.extra")
    fi
    while IFS= read -r tap; do
      run_cmd brew trust --taps "$tap" || status=1
    done < <(grep -hE '^tap "' "${tap_files[@]}" | sed -E 's/^tap "([^"]+)".*/\1/')
  fi

  # Homebrew >= 6 fetches/verifies cask downloads concurrently, which makes
  # concurrent DMG mounts collide ("hdiutil: attach failed - Resource busy").
  # Serialise downloads so casks do not race each other.
  #
  # brew bundle installs the whole Brewfile in one batch and hides its output,
  # so a long run looks frozen. BREW_VERBOSE=1 adds --verbose to show each
  # download and install as it happens. The ${a[@]+"${a[@]}"} form expands an
  # empty array to nothing; bash 3.2 would call a plain "${a[@]}" unbound
  # under set -u.
  local -a verbose_flag=()
  if [ "$BREW_VERBOSE" = "1" ]; then
    verbose_flag=(--verbose)
  fi
  run_cmd env HOMEBREW_DOWNLOAD_CONCURRENCY=1 brew bundle --file "$DOTFILES_ROOT/brew/Brewfile" ${verbose_flag[@]+"${verbose_flag[@]}"} || status=1
  if [ "$INSTALL_EXTRA" = "1" ]; then
    run_cmd env HOMEBREW_DOWNLOAD_CONCURRENCY=1 brew bundle --file "$DOTFILES_ROOT/brew/Brewfile.extra" ${verbose_flag[@]+"${verbose_flag[@]}"} || status=1
  fi

  # Single exit path: stop the keep-alive loop (if we started one) on both
  # the success and the failure path before returning, so no background
  # process ever outlives this function. Kill the whole process group
  # (negative pid) so whichever of `sudo -n true` / `sleep 60` is currently
  # running dies with it, not just the subshell that spawned it. `wait` on a
  # killed job reports the kill signal (143) as its own exit status; `|| true`
  # stops that from being mistaken for step_brew_bundle's own result under
  # errexit callers (bats runs test bodies with `set -e`, and a bare `wait`
  # failure there would abort the function before it reaches `return
  # "$status"`).
  if [ -n "$keepalive" ]; then
    kill -- "-$keepalive" 2>/dev/null || true
    wait "$keepalive" 2>/dev/null || true
  fi
  return "$status"
}

# ---- 4. oh-my-zsh, custom plugins and the powerlevel10k theme ---------------
# Cloned directly (not via the oh-my-zsh installer) so ~/.zshrc is never touched.
step_omz() {
  local custom="$HOME/.oh-my-zsh/custom" status=0
  clone_if_missing https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh" || status=1
  clone_if_missing https://github.com/zsh-users/zsh-autosuggestions.git "$custom/plugins/zsh-autosuggestions" || status=1
  clone_if_missing https://github.com/zsh-users/zsh-syntax-highlighting.git "$custom/plugins/zsh-syntax-highlighting" || status=1
  clone_if_missing https://github.com/zsh-users/zsh-completions.git "$custom/plugins/zsh-completions" || status=1
  clone_if_missing https://github.com/TamCore/autoupdate-oh-my-zsh-plugins.git "$custom/plugins/autoupdate" || status=1
  clone_if_missing https://github.com/romkatv/powerlevel10k.git "$custom/themes/powerlevel10k" || status=1
  return "$status"
}

# ---- 5. Version managers: goenv (git clone) and nvm default Node ------------
# pyenv and nvm themselves come from the Brewfile. One LTS Node is installed so
# that tools expecting `node` on PATH work right after bootstrap.
step_version_managers() {
  local status=0 nvm_prefix nvm_sh
  clone_if_missing https://github.com/go-nv/goenv.git "$HOME/.goenv" || status=1
  run_cmd mkdir -p "$HOME/.nvm" || status=1
  nvm_prefix="$(brew --prefix nvm 2>/dev/null)"
  nvm_sh="$nvm_prefix/nvm.sh"
  if [ -z "$nvm_prefix" ] || [ ! -s "$nvm_sh" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      printf '  [dry-run] %s\n' "nvm install --lts && nvm alias default 'lts/*' (after brew installs nvm)"
    else
      log_warn "nvm not installed; skipping default Node"
    fi
    return "$status"
  fi
  if [ -e "$HOME/.nvm/alias/default" ]; then
    log_skip "nvm default Node already set"
    return "$status"
  fi
  run_cmd bash -c "export NVM_DIR=\"$HOME/.nvm\"; . \"$nvm_sh\"; nvm install --lts && nvm alias default 'lts/*'" || status=1
  return "$status"
}

# ---- 6. Symlinks ---------------------------------------------------------------
step_links() {
  link_manifest "$DOTFILES_ROOT/links.txt" "$DOTFILES_ROOT"
}

# ---- 6b. Secrets map: create ~/.config/secrets/secrets.map once ---------------
# The real map (secret names and where each value comes from) stays out of git.
# It is copied from the example only when it is missing, so edits survive.
# A symlink counts as existing, even when its target is missing.
step_secrets_map() {
  local dir="$HOME/.config/secrets" map="$HOME/.config/secrets/secrets.map" verb="created"
  if [ -e "$map" ] || [ -L "$map" ]; then
    log_skip "$map already exists"
    return 0
  fi
  [ "$DRY_RUN" = "1" ] && verb="would create"
  run_cmd mkdir -p -m 700 "$dir" || return 1
  run_cmd install -m 600 "$DOTFILES_ROOT/secrets/secrets.map.example" "$map" || return 1
  log_ok "$verb $map"
}

# ---- 6c. Claude Code settings: merge the repo base into the live file --------
# ~/.claude/settings.json is a regular file, not a link. Tools such as the
# StreamDeck plugin and iTerm2 add their own hooks by renaming a new file over
# it, which replaces a link. The repo keeps only portable settings. They are
# merged in with a three-way merge (rules in lib/claude-settings-merge.jq): the
# base applied last time, saved in ~/.claude/.dotfiles-settings-base.json,
# shows which values were changed locally and which entries the repo dropped.
# The tools' own entries stay.
# CLAUDE_SETTINGS_BASE overrides the base file (used by tests).

# is_json_object <file> — the file holds exactly one JSON object. An empty
# file counts as an empty object.
is_json_object() {
  jq -se 'length == 0 or (length == 1 and (.[0] | type) == "object")' "$1" >/dev/null 2>&1
}

# save_claude_base <base> <state> — remember the base that was just applied.
save_claude_base() {
  cmp -s "$1" "$2" || cp "$1" "$2"
}

step_claude_settings() {
  local base="${CLAUDE_SETTINGS_BASE:-$DOTFILES_ROOT/claude/settings.json}"
  local live="$HOME/.claude/settings.json"
  local state="$HOME/.claude/.dotfiles-settings-base.json"
  local anc=/dev/null merged changed tmp
  command -v jq >/dev/null 2>&1 ||
    { log_err "jq is not installed; install it (brew install jq), then run again"; return 1; }
  is_json_object "$base" || { log_err "$base is not one JSON object"; return 1; }
  if [ -f "$state" ]; then
    if is_json_object "$state"; then
      anc="$state"
    else
      log_warn "$state is not valid; merging as if no base was applied before"
    fi
  fi

  if [ -e "$live" ]; then
    is_json_object "$live" ||
      { log_err "$live is not one JSON object; fix it by hand, then run again"; return 1; }
    merged="$(jq -n --slurpfile live "$live" --slurpfile base "$base" --slurpfile anc "$anc" \
      --arg home "$HOME" -f "$DOTFILES_ROOT/lib/claude-settings-merge.jq")" || return 1
    if [ ! -L "$live" ] && [ "$(jq -S . "$live")" = "$(jq -S . <<< "$merged")" ]; then
      log_skip "$live already up to date"
      [ "$DRY_RUN" = "1" ] || save_claude_base "$base" "$state" || return 1
      return 0
    fi
    changed="$(jq -rn --slurpfile old "$live" --argjson new "$merged" '
      ($old[0] // {}) as $o
      | [(($o | keys_unsorted) + ($new | keys_unsorted) | unique)[] as $k
         | select($o[$k] != $new[$k]) | $k] | join(", ")')" || return 1
  else
    merged="$(jq . "$base")" || return 1
    changed="new file"
  fi

  if [ "$DRY_RUN" = "1" ]; then
    printf '  [dry-run] update %s (%s)\n' "$live" "${changed:-replace link with a file}"
    return 0
  fi
  mkdir -p "$HOME/.claude" || return 1
  # Back up the content. -L follows an old link to the file it points to.
  if [ -e "$live" ]; then
    mkdir -p "$BACKUP_DIR/.claude" || return 1
    cp -L "$live" "$BACKUP_DIR/.claude/settings.json" || return 1
  fi
  # Write a new file next to the old one, then rename it over the old one.
  # The rename replaces an old link instead of writing into the repo through it.
  tmp="$(mktemp "$HOME/.claude/.settings.json.XXXXXX")" || return 1
  if ! { printf '%s\n' "$merged" > "$tmp" && mv -f "$tmp" "$live"; }; then
    rm -f "$tmp"
    return 1
  fi
  save_claude_base "$base" "$state" || return 1
  log_ok "updated $live (${changed:-replaced link with a file})"
}

# ---- 7. iTerm2: load preferences from the repo -------------------------------
step_iterm2() {
  local folder="$DOTFILES_ROOT/iterm2"
  if [ "$(defaults read com.googlecode.iterm2 PrefsCustomFolder 2>/dev/null)" = "$folder" ] &&
     [ "$(defaults read com.googlecode.iterm2 LoadPrefsFromCustomFolder 2>/dev/null)" = "1" ]; then
    log_skip "iTerm2 already loads preferences from $folder"
    return 0
  fi
  run_cmd defaults write com.googlecode.iterm2 PrefsCustomFolder -string "$folder" || return 1
  run_cmd defaults write com.googlecode.iterm2 LoadPrefsFromCustomFolder -bool true
}

# ---- 8. macOS defaults ----------------------------------------------------------
step_macos() {
  DRY_RUN="$DRY_RUN" bash "$DOTFILES_ROOT/macos/defaults.sh"
}
