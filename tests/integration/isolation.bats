load ../helpers/setup

@test "the dispatcher resolves only staged tools and keeps the caller's environment out" {
  mock defaults
  export SSH_AUTH_SOCK=sentinel XDG_STATE_HOME=sentinel GH_TOKEN=sentinel
  echo untouched > unrelated
  cat > "$HOME/brew/bin/defaults" <<'SCRIPT'
#!/bin/sh
echo reached > "$HOME/decoy"
exit 99
SCRIPT
  chmod +x "$HOME/brew/bin/defaults"
  cat >> "$REPO/src/settings/example.sh" <<'SCRIPT'
example_probe() {
  [ "$PWD" = "$(cd "$1/work" && pwd -P)" ] && [ "$HOME" = "$1/home" ] && [ "$TMPDIR" = "$1/tmp" ] &&
    [ "$DOT_ROOT" = "$(cd "$1/repo" && pwd -P)" ] &&
    [ -z "${SSH_AUTH_SOCK-}${XDG_STATE_HOME-}${GH_TOKEN-}" ] &&
    [ "$(command -v defaults)" = "$HOME/bin/defaults" ] &&
    [ "$(command -v brew)" = "$HOME/guards/brew" ] &&
    [ "$PATH" = "$HOME/bin:$HOME/guards:$HOME/brew/bin" ] || fail "unexpected environment"
}
SCRIPT
  dot_result 0 "✓ example probe" "" check example probe "$BATS_TEST_TMPDIR"
  dot_result 0 "✓ dock visibility hidden" "" check dock
  rm "$HOME/bin/defaults"
  run isolated "$REPO/bin/dot" check dock
  run guard
  [ "$status" -eq 1 ]
  [[ "$output" == *"Unexpected operation: defaults read com.apple.dock autohide"* ]]
  : > "$HOME/unexpected"
  [ ! -e "$HOME/decoy" ]
  [ "$(cat unrelated)" = untouched ]
}

@test "the guard reports forbidden calls even when check swallows every error" {
  cat >> "$REPO/src/settings/example.sh" <<'SCRIPT'
example_forbidden() {
  for tool in op security sudo curl brew open; do
    "$tool" sentinel 2>/dev/null || :
  done
}
SCRIPT
  run isolated "$REPO/bin/dot" check example forbidden sentinel
  [ "$status" -eq 0 ]
  run guard
  [ "$status" -eq 1 ]
  for tool in op security sudo curl brew open; do
    [[ "$output" == *"Unexpected operation: $tool sentinel"* ]]
  done
  : > "$HOME/unexpected"
}
