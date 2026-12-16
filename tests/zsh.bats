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

# fake_goenv — a fake goenv in $HOME/.goenv. Its `init -` output prints the
# GOENV_PATH_ORDER value it sees, then changes PATH the same way the real
# goenv-init does: it adds the shims only when they are not already on PATH,
# at the front for "front" and at the end otherwise.
# It also creates two fake go commands: one in the goenv shims and one in
# $BATS_TEST_TMPDIR/system, which stands for /opt/homebrew/bin.
fake_goenv() {
  mkdir -p "$HOME/.goenv/bin" "$HOME/.goenv/shims" "$BATS_TEST_TMPDIR/system"
  cat > "$HOME/.goenv/bin/goenv" <<'EOF'
#!/bin/bash
cat <<'INIT'
echo "init sees GOENV_PATH_ORDER=$GOENV_PATH_ORDER"
case ":$PATH:" in
  *":$GOENV_ROOT/shims:"*) ;;
  *) if [ "$GOENV_PATH_ORDER" = front ]; then PATH="$GOENV_ROOT/shims:$PATH"; else PATH="$PATH:$GOENV_ROOT/shims"; fi ;;
esac
INIT
EOF
  printf '#!/bin/sh\necho goenv-go\n' > "$HOME/.goenv/shims/go"
  printf '#!/bin/sh\necho system-go\n' > "$BATS_TEST_TMPDIR/system/go"
  chmod +x "$HOME/.goenv/bin/goenv" "$HOME/.goenv/shims/go" "$BATS_TEST_TMPDIR/system/go"
  ln -s "$REPO_ROOT/zsh/zshrc" "$HOME/.zshrc"
}

# The calling shell may already export these variables (for example from
# ~/.goenvrc). env -u removes them, so the tests prove what zsh/tools.zsh does.
GOENV_CLEAN_ENV=(env -u GOENV_PATH_ORDER -u GOROOT -u GOPATH)

@test "goenv init sees GOENV_PATH_ORDER=front, so goenv does not print the PATH warning" {
  fake_goenv
  run "${GOENV_CLEAN_ENV[@]}" zsh -ic 'true'
  [[ "$output" == *"init sees GOENV_PATH_ORDER=front"* ]] || false
}

@test "goenv go is found before the system go in a new shell" {
  # Homebrew installs its own go in /opt/homebrew/bin (golangci-lint needs it).
  fake_goenv
  run "${GOENV_CLEAN_ENV[@]}" PATH="$BATS_TEST_TMPDIR/system:$STUB_BIN:/usr/bin:/bin" zsh -ic 'go'
  [ "${lines[${#lines[@]}-1]}" = "goenv-go" ]
}

@test "goenv go is found first even when PATH already has the shims at the end" {
  # A shell started from another shell (or a tmux pane) gets the parent's PATH.
  # goenv init does not change PATH when the shims are already on it.
  fake_goenv
  run "${GOENV_CLEAN_ENV[@]}" PATH="$BATS_TEST_TMPDIR/system:$STUB_BIN:/usr/bin:/bin:$HOME/.goenv/shims" zsh -ic 'go'
  [ "${lines[${#lines[@]}-1]}" = "goenv-go" ]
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
