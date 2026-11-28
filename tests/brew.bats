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
  # YouTube Music comes from the pear-devs/pear tap, not an official cask.
  # The app moved from th-ch/youtube-music to pear-devs/pear-desktop, and the
  # old th-ch/homebrew-youtube-music tap repository was deleted. `brew bundle
  # list` prints casks by their short name only (never tap-qualified, unlike
  # formulae), so the observable proof is that the tap itself is declared.
  [[ "$output" == *"pear-devs/pear"* ]] || false
  [[ "$output" == *"pear-desktop"* ]] || false
  [[ "$output" != *"th-ch/youtube-music"* ]] || false
  # browserosaurus was discontinued; Homebrew disabled the cask on 2026-08-30.
  [[ "$output" != *"browserosaurus"* ]] || false
}

@test "Brewfile.extra parses" {
  run brew bundle list --file "$REPO_ROOT/brew/Brewfile.extra" --all
  [ "$status" -eq 0 ]
  [[ "$output" == *"reaper"* ]] || false
}
