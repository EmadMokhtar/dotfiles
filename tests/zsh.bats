load helpers

setup() { make_sandbox; }

@test "every zsh file parses" {
  for f in "$REPO_ROOT"/zsh/zshrc "$REPO_ROOT"/zsh/zprofile "$REPO_ROOT"/zsh/*.zsh; do
    zsh -n "$f"
  done
}

@test "zshrc resolves DOTFILES through the symlink and loads without errors" {
  ln -s "$REPO_ROOT/zsh/zshrc" "$HOME/.zshrc"
  run zsh -ic 'echo "DOTFILES=$DOTFILES"; alias vim; type mkd; type path_prepend'
  [ "$status" -eq 0 ]
  [[ "$output" == *"DOTFILES=$REPO_ROOT"* ]] || false
  [[ "$output" == *"vim=nvim"* ]] || false
  [[ "$output" == *"mkd is a shell function"* ]] || false
  [[ "$output" != *"no such file"* ]] || false
  [[ "$output" != *"command not found"* ]] || false
}

@test "path_prepend ignores missing directories and duplicates" {
  # $HOME/bin is created here, before PATH is restricted below: on macOS
  # mkdir lives in /bin, not /usr/bin, so calling it after "PATH=/usr/bin"
  # inside the subshell would itself fail with "command not found".
  mkdir -p "$HOME/bin"
  run zsh -c "
    source '$REPO_ROOT/zsh/path.zsh'
    PATH=/usr/bin
    path_prepend /nonexistent/dir
    path_prepend /usr/bin
    path_prepend '$HOME/bin'
    path_prepend '$HOME/bin'
    echo \$PATH"
  [ "$output" = "$HOME/bin:/usr/bin" ]
}

@test "zprofile only adds directories that exist" {
  run zsh -c "PATH=/usr/bin; source '$REPO_ROOT/zsh/zprofile'; echo \$PATH"
  [[ "$output" != *"Toolbox/scripts"* ]] || [ -d "$HOME/Library/Application Support/JetBrains/Toolbox/scripts" ]

  mkdir -p "$HOME/.docker/bin"
  run zsh -c "PATH=/usr/bin:$HOME/.docker/bin; source '$REPO_ROOT/zsh/zprofile'; print -l \${(s.:.)PATH}"
  [ "$(printf '%s\n' "$output" | grep -c '\.docker/bin$')" -eq 1 ]
}

@test "goenv init runs with GOENV_PATH_ORDER=front" {
  # Homebrew installs its own go (golangci-lint needs it). goenv must put its
  # shims before /opt/homebrew/bin, or the Homebrew go wins and goenv warns.
  # The fake goenv prints the value that its init code would see.
  mkdir -p "$HOME/.goenv/bin"
  cat > "$HOME/.goenv/bin/goenv" <<'EOF'
#!/bin/bash
echo 'echo "init sees GOENV_PATH_ORDER=$GOENV_PATH_ORDER"'
EOF
  chmod +x "$HOME/.goenv/bin/goenv"
  ln -s "$REPO_ROOT/zsh/zshrc" "$HOME/.zshrc"
  # env -u: the calling shell may already export the variable; drop it so the
  # test proves that zsh/tools.zsh sets it.
  run env -u GOENV_PATH_ORDER zsh -ic 'true'
  [[ "$output" == *"init sees GOENV_PATH_ORDER=front"* ]] || false
}

@test "claude runs through secret when secret is installed" {
  ln -s "$REPO_ROOT/zsh/zshrc" "$HOME/.zshrc"
  stub secret
  run zsh -ic 'claude --version'
  [ "$status" -eq 0 ]
  [ "$(calls_matching 'secret run --optional GITHUB_PERSONAL_ACCESS_TOKEN CLAUDE_CODE_OAUTH_TOKEN -- claude --version')" -eq 1 ]
}

@test "claude is not wrapped when secret is not installed" {
  ln -s "$REPO_ROOT/zsh/zshrc" "$HOME/.zshrc"
  PATH="$STUB_BIN:/usr/bin:/bin" run zsh -ic 'whence -w claude'
  [[ "$output" != *"claude: function"* ]] || false
}

@test "claude still starts, with a warning, when the secrets map is missing" {
  ln -s "$REPO_ROOT/zsh/zshrc" "$HOME/.zshrc"
  ln -s "$REPO_ROOT/bin/secret" "$STUB_BIN/secret"
  stub claude 'echo claude-started'
  run zsh -ic 'claude --version'
  [ "$status" -eq 0 ]
  [[ "$output" == *"claude-started"* ]] || false
  [[ "$output" == *"continuing without secrets"* ]] || false
}
