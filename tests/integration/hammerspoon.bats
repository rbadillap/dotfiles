load ../helpers/setup

windows() {
  mock defaults git id pgrep open chmod killall sleep
  config="$HOME/.hammerspoon"
  live="$HOME/.local/share/dotfiles/live"
  mkdir -p "$config" "$live"
  touch "$live/.git"
  cp -R "$REPO/config" "$live"
  for file in "$live"/config/home/.hammerspoon/*.lua; do
    ln -s "$file" "$config/"
  done
  awk '/^hammerspoon tile / {
    split($4, range, "-")
    print "# >>> [" $3 "]"
    print $3, range[1], range[2]
    print "# <<< [" $3 "]"
  }' "$REPO/config/windows.conf" > "$config/tiles"
  echo stopped > "$HOME/process"
}

@test "Hammerspoon check stays passive and apply starts a stopped app once with matching files" {
  windows
  dot_result 1 "Hammerspoon is not running" "" check windows
  [[ "$output" == *"Open Hammerspoon or run 'dot apply windows'"* ]]
  [ "$(cat "$HOME/process")" = stopped ]
  dot_result 0 "config linked" "open Hammerspoon" apply windows
  dot_result 0 "config linked" "" apply windows
}

@test "Hammerspoon opens after the links and all six shortcuts are ready" {
  windows
  rm "$config/init.lua" "$config/tiles"
  writes=$(printf 'write tiles\n%.0s' {1..6})
  dot_result 0 "Restarted Hammerspoon" "$writes"$'\nkillall Hammerspoon\nopen Hammerspoon' apply windows
  [ -L "$config/init.lua" ]
}

@test "Hammerspoon restarts once when a shortcut changes and skips a repeat" {
  windows
  echo running > "$HOME/process"
  sed 's/^cmd+opt+left 0 25$/cmd+opt+left 0 33/' "$config/tiles" > expected
  dot_result 0 "Restarted Hammerspoon" $'write tiles\nkillall Hammerspoon\nopen Hammerspoon' apply hammerspoon tile cmd+opt+left 0-33
  diff -u expected "$config/tiles"
  dot_result 0 "hammerspoon tile" "" apply hammerspoon tile cmd+opt+left 0-33
}

@test "Hammerspoon restarts when only a link changes" {
  windows
  echo running > "$HOME/process"
  rm "$config/windows.lua"
  dot_result 1 "windows.lua" "" check windows
  dot_result 0 "Restarted Hammerspoon" $'killall Hammerspoon\nopen Hammerspoon' apply windows
  dot_result 0 "config linked" "" apply windows
}

@test "Hammerspoon skips an inconclusive process check and reports launch failures" {
  windows
  echo inaccessible > "$HOME/process"
  dot_result 1 "Cannot check Hammerspoon" "" apply windows
  echo error > "$HOME/process"
  dot_result 1 "Cannot check Hammerspoon" "" apply windows
  echo stopped > "$HOME/process"
  touch "$HOME/refuse"
  dot_result 1 "Could not open Hammerspoon" "open Hammerspoon" apply windows
}

@test "a failed Hammerspoon restart returns 1 and later restarts still run" {
  windows
  echo running > "$HOME/process"
  rm "$config/init.lua"
  touch "$HOME/refuse"
  echo 0 > "$HOME/autohide"
  cat "$REPO/config/dock.conf" >> "$REPO/config/windows.conf"

  dot_result 1 "Could not restart Hammerspoon" "defaults write com.apple.dock autohide -bool true
killall Hammerspoon
open Hammerspoon
killall Dock" apply windows
  [[ "$output" == *"Restarted Dock."* ]]
  [[ "$output" == *"Errors found."* ]]
  [ -L "$config/init.lua" ]
  rm "$HOME/refuse"
  dot_result 0 "config linked" "open Hammerspoon" apply windows
}

@test "Hammerspoon stays closed for an unrelated setting or a broken config" {
  windows
  dot_result 0 "native-tiling" "" apply windows native-tiling false
  rm "$live/config/home/.hammerspoon/windows.lua"
  dot_result 1 "isn't in the live copy" "" apply windows
}

@test "window check counts declarations and reports only observable health" {
  windows
  echo running > "$HOME/process"
  cp "$config/tiles" before
  dot_result 0 "Hammerspoon running" "" check windows
  [[ "$output" == *"6 shortcuts configured"* && "$output" == *"Accessibility and active shortcuts unverified"* ]]
  [[ "$output" != *"Launch on Login enabled"* && "$output" == *"Hammerspoon console"* ]]
  sed -i '' '/^hammerspoon tile cmd+shift/d' "$REPO/config/windows.conf"
  dot_result 0 "3 shortcuts configured" "" check windows
  diff -u before "$config/tiles"
  [ "$(cat "$HOME/process")" = running ]
}

@test "window check distinguishes failed inspection from a stopped app" {
  windows
  for state in inaccessible error; do
    echo "$state" > "$HOME/process"
    dot_result 1 "Cannot check Hammerspoon" "" check windows
    [[ "$output" == *"Activity Monitor"* && "$output" != *"not running"* ]]
    [[ "$output" != *"dot apply"* && "$output" != *"process list unavailable"* ]]
  done
  touch "$HOME/no-user"
  : > "$HOME/calls"
  for mode in check apply; do
    dot_result 1 "Cannot check Hammerspoon" "" "$mode" windows
    [[ "$output" != *"PRIVATE_FIXTURE"* && "$output" != *"not running"* ]]
  done
  run grep -q pgrep "$HOME/calls"
  [ "$status" = 1 ]
}

@test "window check requests an exact process match for this user only" {
  windows
  for state in other-user helper; do
    echo "$state" > "$HOME/process"
    dot_result 1 "Hammerspoon is not running" "" check windows
  done
  [ "$(grep -cx 'pgrep -x -u 501 Hammerspoon' "$HOME/calls")" = 2 ]
}

@test "full check probes Hammerspoon once and unrelated or single checks skip it" {
  windows
  mock shasum
  echo running > "$HOME/process"
  mkdir -p "$HOME/.local/state/dotfiles"
  printf '%064d\n' 1 > "$HOME/.local/state/dotfiles/dotfiles-dot-toml.sha256"
  dot_result 0 "Hammerspoon running" "" check
  [ "$(grep -c pgrep "$HOME/calls")" = 1 ]
  : > "$HOME/calls"
  dot_result 0 "config linked" "" check hammerspoon config linked
  dot_result 0 "tile" "" check hammerspoon tile cmd+opt+left 0-25
  dot_result 0 "dock visibility" "" check dock
  echo 'windows native-tiling false' > "$REPO/config/windows.conf"
  dot_result 0 "native-tiling" "" check windows
  [[ "$output" != *"Hammerspoon"* ]]
  run grep -q pgrep "$HOME/calls"
  [ "$status" = 1 ]
}

@test "window Lua keeps working shortcuts after a rejected or throwing binding" {
  windows
  run isolated "$DOT_TEST_LUA" -E "$FIXTURES/windows.lua" "$REPO/config/home/.hammerspoon/windows.lua" "$config" bindings
  [ "$status" = 0 ]
}

@test "window Lua checks Accessibility without prompting and keeps errors private" {
  windows
  run isolated "$DOT_TEST_LUA" -E "$FIXTURES/windows.lua" "$REPO/config/home/.hammerspoon/windows.lua" "$config" permission
  [ "$status" = 0 ]
}

@test "window Lua explains missing and partially readable shortcut files" {
  windows
  run isolated "$DOT_TEST_LUA" -E "$FIXTURES/windows.lua" "$REPO/config/home/.hammerspoon/windows.lua" "$config" file
  [ "$status" = 0 ]
}
