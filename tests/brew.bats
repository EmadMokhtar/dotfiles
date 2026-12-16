load helpers

@test "Brewfile parses and lists the expected items" {
  run brew bundle list --file "$REPO_ROOT/brew/Brewfile" --all
  [ "$status" -eq 0 ]
  [[ "$output" == *"nvm"* ]] || false
  [[ "$output" == *"visual-studio-code"* ]] || false
  [[ "$output" != *$'\nnode\n'* ]] || false
  # terraform moved to the hashicorp/tap tap; it is no longer in homebrew-core
  [[ "$output" == *"hashicorp/tap/terraform"* ]] || false
  [[ "$output" != *$'\nterraform\n'* ]] || false
  # YouTube Music was removed. Its old th-ch/youtube-music tap was deleted,
  # and the new pear-devs/pear cask has no checksum and turns off the macOS
  # quarantine check, so it is not installed from here.
  [[ "$output" != *"youtube-music"* ]] || false
  [[ "$output" != *"pear-devs/pear"* ]] || false
  [[ "$output" != *"pear-desktop"* ]] || false
  # browserosaurus was discontinued; Homebrew disabled the cask on 2026-08-30.
  [[ "$output" != *"browserosaurus"* ]] || false
  # fonts used by Zed (editors/zed/settings.json) and the p10k prompt.
  # grep -x matches whole lines only: font-jetbrains-mono must not match
  # font-jetbrains-mono-nerd-font.
  grep -qx font-ubuntu <<<"$output"
  grep -qx font-jetbrains-mono <<<"$output"
  grep -qx font-jetbrains-mono-nerd-font <<<"$output"
}

@test "Brewfile.extra parses" {
  run brew bundle list --file "$REPO_ROOT/brew/Brewfile.extra" --all
  [ "$status" -eq 0 ]
  [[ "$output" == *"reaper"* ]] || false
}
