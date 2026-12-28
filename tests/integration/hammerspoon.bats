load ../helpers/setup

windows() {
  mock defaults git id pgrep open chmod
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
  dot_result 0 "config linked" "" check windows
  run grep -q pgrep "$HOME/calls"
  [ "$status" = 1 ]
  dot_result 0 "config linked" "open Hammerspoon" apply windows
  dot_result 0 "config linked" "" apply windows
}

@test "Hammerspoon opens after the links and all six shortcuts are ready" {
  windows
  rm "$config/init.lua" "$config/tiles"
  writes=$(printf 'write tiles\n%.0s' {1..6})
  dot_result 0 "config linked" "$writes"$'\nopen Hammerspoon' apply windows
  [ -L "$config/init.lua" ]
}

@test "Hammerspoon stays open when shortcuts change" {
  windows
  echo running > "$HOME/process"
  sed 's/^cmd+opt+left 0 25$/cmd+opt+left 0 33/' "$config/tiles" > expected
  dot_result 0 "Reload Config" "write tiles" apply hammerspoon tile cmd+opt+left 0-33
  diff -u expected "$config/tiles"
  dot_result 0 "hammerspoon tile" "" apply hammerspoon tile cmd+opt+left 0-33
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

@test "Hammerspoon stays closed for an unrelated setting or a broken config" {
  windows
  dot_result 0 "native-tiling" "" apply windows native-tiling false
  rm "$live/config/home/.hammerspoon/windows.lua"
  dot_result 1 "isn't in the live copy" "" apply windows
}
