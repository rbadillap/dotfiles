load ../helpers/setup

windows() {
  mock mv defaults git id pgrep open chmod killall sleep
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

unsafe_tiles() {
  cp "$tiles" prior
  for mode in check apply; do
    dot_result 1 "$1" "" "$mode" windows
    [[ "$output" != *PRIVATE_FIXTURE* ]]
    cmp prior "$tiles"
  done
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
  dot_result 0 "Restarted Hammerspoon" $'write tiles\nkillall Hammerspoon\nopen Hammerspoon' apply windows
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

@test "a failed Hammerspoon restart returns 1 and independent restarts still run" {
  windows
  echo running > "$HOME/process"
  rm "$config/init.lua"
  touch "$HOME/refuse"
  echo 0 > "$HOME/autohide"
  cat "$REPO/config/dock.conf" >> "$REPO/config/windows.conf"

  dot_result 1 "Could not restart Hammerspoon" "defaults write com.apple.dock autohide -bool true
killall Dock
killall Hammerspoon
open Hammerspoon" apply windows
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
  dot_result 1 "3 shortcuts configured" "" check windows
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
  : > "$config/tiles"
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

# Each scenario starts with two managed shortcuts and unrelated user text.
two_tiles() {
  windows
  echo running > "$HOME/process"
  conf="$REPO/config/windows.conf"
  tiles="$config/tiles"
  head -3 "$conf" > header
  head -5 "$conf" > original
  cp original "$conf"
  head -6 "$tiles" > pair
  printf '# personal\nctrl+a 10 20\n' > manual
  cat manual pair > "$tiles"
  chmod 600 "$tiles"
  cp "$tiles" before
  reload=$'write tiles\nkillall Hammerspoon\nopen Hammerspoon'
}

reconcile() {
  cp "$tiles" prior
  dot_result 1 "$1" "" check windows
  cmp prior "$tiles"
  dot_result 0 "$1" "$reload" apply windows
  [[ $(stat -f %Lp "$tiles") == 600 ]]
  diff -u expected "$tiles"
  touch -t 200101010000 "$tiles" stamp
  dot_result 0 "$2 shortcut" "" check windows
  dot_result 0 "hammerspoon tile" "" apply windows
  [[ ! "$tiles" -nt stamp ]]
  cmp expected "$tiles"
}

@test "tile set removes one obsolete block and restores it after the declaration returns" {
  two_tiles
  sed -i '' '/cmd+opt+left/d' "$conf"
  cat manual > expected
  tail -3 pair >> expected
  reconcile 'cmd+opt+left' 1
  cp original "$conf"
  head -3 pair >> expected
  reconcile 'cmd+opt+left' 2
}

@test "tile set renames in one write and releases the obsolete identity" {
  two_tiles
  sed -i '' 's/left/right/' "$conf"
  cat manual > expected
  tail -3 pair >> expected
  head -3 pair | sed 's/left/right/' >> expected
  reconcile 'cmd+opt+right' 2
}

@test "tile set resizes without moving anything and ignores declaration and modifier order" {
  two_tiles
  sed -i '' 's/0-25/0-30/' "$conf"
  sed 's/0 25/0 30/' before > expected
  reconcile 'cmd+opt+left' 2
  { cat header; tail -1 original; echo 'hammerspoon tile opt+cmd+left 0-30'; } > "$conf"
  dot_result 0 "hammerspoon tile" "" apply windows
  cmp expected "$tiles"
}

@test "tile set removes the last shortcuts and keeps an empty file readable" {
  two_tiles
  cp header "$conf"
  cp manual expected
  reconcile 'cmd+opt+left' 0
  cp pair "$tiles"
  : > expected
  reconcile 'cmd+opt+up' 0
}

@test "tile set protects declarations in other files, resolves references and applies all once" {
  two_tiles
  echo 'combo = "opt+cmd+up"' >> "$REPO/dot.toml"
  echo 'range = "35-70"' >> "$REPO/dot.toml"
  echo 0 > "$HOME/autohide"
  cp header "$conf"
  for name in aa zz; do
    other="$REPO/config/$name.conf"
    echo "hammerspoon tile \$desktop.combo \$desktop.range" > "$other"
    cp before "$tiles"
    dot_result 1 "cmd+opt+left" "" check windows
    dot_result 0 "cmd+opt+left" "$reload" apply windows
    grep -qx 'cmd+opt+up 35 75' "$tiles"
    [ "$(cat "$HOME/autohide")" = 0 ]
    echo 1 > "$HOME/autohide"
    cp before "$tiles"
    dot_result 0 "cmd+opt+left" "$reload" apply
    grep -qx 'cmd+opt+up 35 70' "$tiles"
    [ "$(wc -l < "$tiles")" -eq 5 ]
    dot_result 0 "hammerspoon tile" "" apply
    echo 0 > "$HOME/autohide"
    rm "$other"
  done
}

@test "tile set leaves other shortcuts alone for single settings and unrelated scopes" {
  two_tiles
  cp header "$conf"
  dot_result 0 "tile" "" check hammerspoon tile cmd+opt+left 0-25
  dot_result 0 "dock visibility" "" apply dock
  cmp before "$tiles"
  printf '# tail without newline' >> "$tiles"
  sed 's/0 25/0 30/' before > expected
  printf '# tail without newline' >> expected
  dot_result 0 "tile" "$reload" apply hammerspoon tile opt+cmd+left 0-30
  cmp expected "$tiles"
}

@test "tile set rejects partial input, duplicate declarations, invalid ranges and manual conflicts" {
  two_tiles
  sed -i '' 's/0-25/0-30/' "$conf"
  for line in 'tile opt+cmd+left 0-90' 'tile cmd+cmd+a 0-30' 'tile ctrl+a 10-50' \
      'tile cmd+x 100-101' 'tile cmd+y 1-2 extra' 'tile cmd+b' 'tile cmd++z 1-2' \
      "tile \$desktop.missing 0-50" 'til cmd+b 1-2'; do
    echo "hammerspoon $line" > "$REPO/config/other.conf"
    unsafe_tiles "tiles"
  done
  rm "$REPO/config/other.conf"
  ln -s missing "$REPO/config/other.conf"
  unsafe_tiles "dot check"
  rm "$conf" "$REPO/config/other.conf"
  dot_result 1 "windows.conf" "" apply
  cmp before "$tiles"
}

@test "tile set refuses ambiguous blocks without printing private lines" {
  two_tiles
  cp header "$conf"
  for line in '# >>> [cmd+opt+left]' '# <<< [cmd+opt+right]' 'PRIVATE_FIXTURE' \
      'cmd+opt+right 0 25' 'cmd+opt+left 5 1' '# >>> [incomplete'; do
    { head -1 pair; echo "$line"; tail -4 pair; } > "$tiles"
    unsafe_tiles "line"
  done
  for line in '# >>> [ctrl+a]' '# <<< [ctrl+a]' 'opt+cmd+left 0 10'; do
    cp before "$tiles"
    echo "$line" >> "$tiles"
    unsafe_tiles "line"
  done
  cat pair pair > "$tiles"
  unsafe_tiles "line"
}

@test "tile set leaves the old file and app intact when replacement fails" {
  two_tiles
  cp header "$conf"
  touch "$HOME/refuse-write"
  dot_result 1 "tiles" "" apply windows
  cmp before "$tiles"
  [[ -z $(find "$config" -name ".tiles.*") ]]
}

@test "tile set protects unreadable files, binary input and hard links even when a link changes" {
  two_tiles
  cp header "$conf"
  rm "$config/init.lua"
  printf '\000PRIVATE_FIXTURE' >> "$tiles"
  unsafe_tiles "Cannot read tiles"
  cp before "$tiles"
  ln "$tiles" hard
  dot_result 1 "hard links" "" apply windows
  cmp before "$tiles"
  [[ "$tiles" -ef hard ]]
  rm "$tiles"
  ln -s absent "$tiles"
  dot_result 1 "Cannot read tiles" "" apply windows
  [[ -L "$tiles" && ! -e "$tiles" ]]
}

@test "tile set checks full drift, protects manual text and creates an empty file once" {
  two_tiles
  mock shasum
  mkdir -p "$HOME/.local/state/dotfiles"
  printf '%064d\n' 1 > "$HOME/.local/state/dotfiles/dotfiles-dot-toml.sha256"
  cp header "$conf"
  dot_result 1 "cmd+opt+left: obsolete" "" check
  cmp before "$tiles"
  rm "$tiles"
  dot_result 0 "tiles" "$reload" apply windows
  [[ -f "$tiles" && ! -s "$tiles" ]]
  dot_result 0 "0 shortcuts" "" check
  dot_result 0 "hammerspoon tile" "" apply
}

@test "tile set preserves the preceding newline when the last block has no final newline" {
  two_tiles
  cp header "$conf"
  { cat manual; printf '# >>> [cmd+x]\ncmd+x 1 2\n# <<< [cmd+x]'; } > "$tiles"
  dot_result 0 "cmd+x" "$reload" apply windows
  cmp manual "$tiles"
}

@test "tile set rejects a manual binding using the native alt spelling" {
  two_tiles
  cp manual "$tiles"
  echo 'alt+cmd+left 0 30' >> "$tiles"
  unsafe_tiles "Manual shortcut conflict"
}

@test "Hammerspoon reloads a repaired link despite an unrelated mise failure" {
  windows
  mock mise
  echo running > "$HOME/process"
  rm "$config/init.lua"
  echo 'mise tools installed' > "$REPO/config/unrelated.conf"

  dot_result 1 "? mise tools" $'killall Hammerspoon\nopen Hammerspoon' apply
  [[ -L "$config/init.lua" && "$output" == *"Restarted Hammerspoon."* ]]
  rm "$REPO/config/unrelated.conf"
  dot_result 0 "config linked" "" apply
}

@test "Hammerspoon waits for both Lua sources before applying a resize" {
  windows
  echo running > "$HOME/process"
  cp "$config/tiles" original
  rm "$live/config/home/.hammerspoon/windows.lua"
  sed -i '' 's/left 0-25/left 0-33/' "$REPO/config/windows.conf"

  dot_result 1 "windows.lua" "" apply windows
  cmp original "$config/tiles"
  cp "$REPO/config/home/.hammerspoon/windows.lua" "$live/config/home/.hammerspoon/"
  dot_result 0 "Restarted Hammerspoon" $'write tiles\nkillall Hammerspoon\nopen Hammerspoon' apply windows
  grep -qx 'cmd+opt+left 0 33' "$config/tiles"
  dot_result 0 "config linked" "" apply windows
}

@test "Hammerspoon defers link repair until the tile file is valid" {
  windows
  echo running > "$HOME/process"
  rm "$config/windows.lua"
  cp "$config/tiles" original
  echo '# >>> [cmd+x]' >> "$config/tiles"
  dot_result 1 "Cannot reconcile tiles" "" apply windows
  [[ ! -L "$config/windows.lua" ]]
  cp original "$config/tiles"
  dot_result 0 "Restarted Hammerspoon" $'killall Hammerspoon\nopen Hammerspoon' apply windows
  dot_result 0 "config linked" "" apply windows
}

@test "Hammerspoon tile-only apply preserves the file until the current Lua links are readable" {
  windows
  echo running > "$HOME/process"
  cp "$config/tiles" original
  rm "$config/windows.lua"
  dot_result 1 "cannot read windows.lua" "" apply hammerspoon tile cmd+opt+left 0-33
  cmp original "$config/tiles"
  [[ ! -L "$config/windows.lua" ]]
  dot_result 0 "Restarted Hammerspoon" $'killall Hammerspoon\nopen Hammerspoon' apply hammerspoon config linked
  dot_result 0 "config linked" "" apply hammerspoon config linked
  cmp original "$config/tiles"
}
