load ../helpers/setup

windows() {
  mock defaults git id pgrep launchctl open sleep chmod
  ln -s "$TEST_LUA" "$HOME/bin/lua"
  cp "$FIXTURES/hammerspoon.lua" "$HOME/"
  app="$HOME/Applications/Hammerspoon.app/Contents/MacOS"
  mkdir -p "$app"
  touch "$app/Hammerspoon"
  chmod +x "$app/Hammerspoon"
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
  echo false > "$HOME/login"
}

@test "Hammerspoon starts once with matching files and a stopped app" {
  windows
  dot_result 0 "hammerspoon config linked" $'open Hammerspoon\nlogin true' apply windows
  dot_result 0 "hammerspoon config linked" "" apply windows
}

running() {
  echo running > "$HOME/process"
  echo yes > "$HOME/already-open"
}

@test "Hammerspoon check distinguishes the process from unknown login state without writes" {
  windows
  dot_result 1 "Hammerspoon: stopped → running" "" check windows
  [[ "$output" == *"Launch on Login unknown"* ]]
  running
  dot_result 0 "Hammerspoon is running" "" check windows
  [[ "$output" == *"Launch on Login unknown"* ]]
  [[ "$output" != *"✓ hammerspoon launch-at-login"* ]]
  [ ! -e "$config/.dot-startup" ]
  run grep -E 'open |read login|launchctl |sleep ' "$HOME/calls"
  [ "$status" = 1 ]
}

@test "Hammerspoon keeps an existing registration across a quit and two applies" {
  windows
  echo true > "$HOME/login"
  touch -t 200101010000 "$config/tiles" "$HOME/login" "$HOME/stamp"
  dot_result 1 "Launch on Login unknown" "" check windows
  dot_result 0 "reports Launch on Login true" "open Hammerspoon" apply windows
  dot_result 0 "reports Launch on Login true" "" apply windows
  [[ ! "$config/tiles" -nt "$HOME/stamp" && ! "$HOME/login" -nt "$HOME/stamp" ]]
  echo stopped > "$HOME/process"
  dot_result 0 "config linked" "" apply hammerspoon config linked
  [ "$(cat "$HOME/process")" = stopped ]
}

@test "Hammerspoon enables and rolls back through the running app without IPC or reload" {
  windows
  running
  echo untouched > "$HOME/other-login"
  dot_result 0 "false → true" "login true" apply windows
  [ "$(grep -c 'read login' "$HOME/calls")" = 2 ]
  dot_result 0 "true → false" "login false" apply hammerspoon launch-at-login false
  dot_result 0 "reports Launch on Login false" "" apply hammerspoon launch-at-login false
  [ "$(cat "$HOME/login")" = false ]
  [ "$(cat "$HOME/other-login")" = untouched ]
  [ "$(cat "$HOME/process")" = running ]
  [ ! -e "$config/.dot-startup" ]
}

@test "Hammerspoon finishes linking and writing tiles before a single launch or reload" {
  windows
  rm "$config/startup.lua" "$config/tiles"
  writes=$(printf 'write tiles\n%.0s' {1..6})
  dot_result 0 "reports Launch on Login true" "$writes"$'\nopen Hammerspoon\nlogin true' apply windows
  running
  rm "$config/tiles"
  echo false > "$HOME/login"
  dot_result 0 "reports Launch on Login true" "$writes"$'\nreload\nlogin true' apply windows
  dot_result 0 "reports Launch on Login true" "" apply windows
}

@test "Hammerspoon reloads a changed module behind an unchanged link only on a config apply" {
  windows
  running
  echo true > "$HOME/login"
  echo version > "$HOME/updated"
  dot_result 0 "reports Launch on Login true" "" apply hammerspoon launch-at-login true
  dot_result 0 "reports Launch on Login true" "reload" apply windows
}

@test "Hammerspoon opt-out never starts a closed app and omission leaves login alone" {
  windows
  echo true > "$HOME/login"
  dot_result 0 "Launch on Login unknown" "" check hammerspoon launch-at-login false
  dot_result 1 "uncheck Launch on Login" "" apply hammerspoon launch-at-login false
  sed -i '' '/launch-at-login/d' "$REPO/config/windows.conf"
  dot_result 0 "config linked" "" check windows
  dot_result 0 "config linked" "" apply windows
  running
  dot_result 0 "block added" $'write tiles\nreload' apply hammerspoon tile cmd+opt+a 0-20
  [ "$(cat "$HOME/login")" = true ]
  run grep 'read login' "$HOME/calls"
  [ "$status" = 1 ]
}

@test "Hammerspoon rejects missing, invalid and extra values before probing" {
  windows
  for mode in check apply; do
    dot_result 1 "expected true or false" "" "$mode" hammerspoon launch-at-login
    dot_result 1 "expected true or false" "" "$mode" hammerspoon launch-at-login yes
    dot_result 1 "expected true or false" "" "$mode" hammerspoon launch-at-login true false
  done
  [ ! -s "$HOME/calls" ]
}

@test "Hammerspoon requires the app, its live links and a graphical session" {
  windows
  touch "$HOME/headless"
  dot_result 1 "graphical session" "" apply windows
  rm "$HOME/headless" "$config/startup.lua"
  dot_result 1 "live config" "" apply hammerspoon launch-at-login true
  [ ! -e "$config/startup.lua" ]
  rm "$app/Hammerspoon"
  for mode in check apply; do
    dot_result 1 "dot apply apps" "" "$mode" hammerspoon launch-at-login true
  done
}

@test "Hammerspoon treats ambiguous or inaccessible process information as unknown" {
  windows
  for state in inaccessible ambiguous error; do
    echo "$state" > "$HOME/process"
    for mode in check apply; do
      dot_result 1 "process unknown" "" "$mode" windows
    done
  done
}

@test "Hammerspoon reports launch refusal, premature exit and missing first reload" {
  windows
  touch "$HOME/refuse"
  dot_result 1 "launch failed" "open Hammerspoon" apply windows
  rm "$HOME/refuse"
  touch "$HOME/crash"
  echo true > "$HOME/login"
  dot_result 1 "didn't stay running" "open Hammerspoon" apply windows
  running
  touch "$HOME/timeout"
  : > "$HOME/calls"
  dot_result 1 "Reload Config" "" apply windows
  [ "$(grep -c 'sleep 0.25' "$HOME/calls")" = 40 ]
  [ ! -e "$config/.dot-startup" ]
}

@test "Hammerspoon fails closed on inaccessible reads and checks a refused write" {
  windows
  running
  for state in unknown error; do
    echo "$state" > "$HOME/login"
    dot_result 1 "couldn't verify" "" apply windows
  done
  echo refused > "$HOME/login"
  dot_result 1 "couldn't verify" "login true" apply windows
  [[ "$output" != *"reports Launch on Login true"* ]]
  [ ! -e "$config/.dot-startup" ]
}

@test "Hammerspoon ignores absent, malformed and expired requests on a normal launch" {
  windows
  run isolated lua "$HOME/hammerspoon.lua"
  [ "$status" -eq 0 ]
  mkdir "$config/.dot-startup"
  echo 'anything reload' > "$config/.dot-startup/request"
  run isolated lua "$HOME/hammerspoon.lua"
  [ "$status" -eq 0 ]
  echo 'true none' > "$config/.dot-startup/request"
  echo 60 > "$HOME/age"
  run isolated lua "$HOME/hammerspoon.lua"
  [ "$status" -eq 0 ]
  [ ! -s "$HOME/effects" ]
  [ ! -s "$HOME/calls" ]
  dot_result 1 "another apply" "" apply windows
  [ -f "$config/.dot-startup/request" ]
}
