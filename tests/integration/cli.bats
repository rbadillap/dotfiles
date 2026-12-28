load ../helpers/setup

@test "a matching Dock preference checks cleanly without effects" {
  mock defaults
  dot_result 0 "✓ dock visibility hidden" "" check dock
  [ "$(cat "$HOME/autohide")" = 1 ]
}

@test "only the first apply corrects Dock drift and restarts the Dock" {
  mock defaults
  echo 0 > "$HOME/autohide"
  dot_result 1 "com.apple.dock autohide: 0 → 1" "" check dock
  [[ "$output" == *"Differences found"* ]]
  [ "$(cat "$HOME/autohide")" = 0 ]

  mock killall sleep pgrep
  dot_result 0 "Restarted Dock" "defaults write com.apple.dock autohide -bool true
killall Dock" apply dock
  rm "$HOME/bin/"{killall,sleep,pgrep}
  [ "$(cat "$HOME/autohide")" = 1 ]
  dot_result 0 "✓ dock visibility hidden" "" check dock
  dot_result 0 "✓ dock visibility hidden" "" apply dock
  [ "$(cat "$HOME/autohide")" = 1 ]
}

@test "usage and configuration errors exit 2 before touching preferences" {
  dot_result 2 "unknown flag '--bad'" "" check --bad
  cp "$FIXTURES/invalid.toml" "$REPO/dot.toml"
  dot_result 2 "dot.toml:2: only strings" "" apply dock
  rm "$REPO/dot.toml"
  dot_result 2 "dot.toml not found" "" check dock
  [ ! -s "$HOME/calls" ]
}

@test "an invalid Dock value fails check and apply before reading preferences" {
  echo 'dock visibility invalid' > "$REPO/config/dock.conf"
  for mode in check apply; do
    dot_result 1 "dock visibility: expected always, autohide or hidden, got 'invalid'" "" "$mode" dock
  done
  [ ! -s "$HOME/calls" ]
}

@test "a failed mise query reports an error and never attempts an install" {
  mock mise
  for mode in check apply; do
    dot_result 1 "mise ls failed: can't tell which tools are missing" "" "$mode" mise tools installed
    [[ "$output" == *"Errors found"* ]]
  done
  [ "$(cat "$HOME/calls")" = "mise ls --global --missing
mise ls --global --missing" ]
}

@test "an inconclusive inspection skips only the dependent action" {
  mock mise defaults
  printf '%s\n' 'mise tools installed' 'dock visibility hidden' > "$REPO/config/mixed.conf"
  echo 0 > "$HOME/autohide"
  dot_result 1 "? mise tools" "" check mixed
  [[ "$output" == *"~ dock visibility"* && "$output" != *"Run 'dot apply'"* ]]
  [[ "$output" != *"Skipped"* && "$output" != *"PRIVATE_FIXTURE"* ]]
  mock killall sleep pgrep
  dot_result 1 "Skipped installation" "defaults write com.apple.dock autohide -bool true
killall Dock" apply mixed
  [[ "$output" == *"Restarted Dock"* && "$output" == *"Other changes may have been applied"* ]]
  [[ "$output" != *"PRIVATE_FIXTURE"* && "$output" != *"✓ mise tools"* ]]
  dot_result 1 "✓ dock visibility" "" apply mixed
}

@test "an optional observation remains informational" {
  echo 'example_note() {
  note "unverified"
}' >> "$REPO/src/settings/example.sh"
  dot_result 0 "unverified" "" check example note test
}
