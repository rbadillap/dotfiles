load ../helpers/setup

@test "GitHub setup checks stay passive and terminal apply installs only missing keys and extensions" {
  mock ssh-add scutil curl
  dot_result 1 "missing" "" check github ssh-key example fixture
  dot_result 1 "not installed" "" check gh extension example/gh-tool
  dot_result 1 "requires your terminal" "" apply github ssh-key example fixture
  dot_result 1 "requires your terminal" "" apply gh extension example/gh-tool

  mock op
  : > "$HOME/terminal"
  dot_result 0 "GitHub signing key" "register authentication
register signing" apply github ssh-key example fixture
  dot_result 0 "gh extension" "install extension" apply gh extension example/gh-tool
  : > "$HOME/calls"
  dot_result 0 "✓ github" "" apply github ssh-key example fixture
  dot_result 0 "✓ gh" "" apply gh extension example/gh-tool
  if grep -q '^op ' "$HOME/calls"; then return 1; fi
}

@test "a marked agent or denied plugin cannot use personal GitHub access as a fallback" {
  : > "$HOME/terminal"
  run isolated /usr/bin/env CODEX_SANDBOX=1 "$REPO/bin/dot" apply gh extension example/gh-tool
  [ "$status" -eq 1 ]
  guard
  mock op
  : > "$HOME/refuse"
  dot_result 1 "extension install example/gh-tool failed" "" apply gh extension example/gh-tool
  [ "$(cat "$HOME/calls")" = 'op plugin run -- gh extension install example/gh-tool' ]
}

@test "denied GitHub key registration stops before a second plugin request" {
  mock ssh-add scutil curl op
  : > "$HOME/terminal"
  : > "$HOME/refuse"
  dot_result 1 "gh ssh-key add failed" "" apply github ssh-key example fixture
  [ "$(grep -c '^op plugin run' "$HOME/calls")" -eq 1 ]
  [ ! -f "$HOME/signing" ]
}
