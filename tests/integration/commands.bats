load ../helpers/setup

# Mirror command discovery without giving a staged command access to a service.
stage_headers() {
  local name file
  for name in "$@"; do
    file="$BATS_TEST_DIRNAME/../../src/commands/dot-$name"
    [ ! -L "$file" ] || return 1
    [ -f "$file" ] || continue
    sed -n '/^#/!q; p' "$file" > "$REPO/src/commands/dot-$name"
    echo 'exit 99' >> "$REPO/src/commands/dot-$name"
    chmod +x "$REPO/src/commands/dot-$name"
  done
}

@test "fork is absent from help, completion and dispatch while clone remains" {
  stage_headers clone fork
  dot_result 0 "clone:" "" --help
  [[ "$output" != *"fork:"* ]] || return 1
  dot_result 0 "clone:" "" __complete
  [[ "$output" != *"fork:"* ]] || return 1
  dot_result 2 "unknown command 'fork'" "" fork example/demo
  [ ! -s "$HOME/calls" ]
}

@test "auth and auth status are absent from help, completion and dispatch" {
  stage_headers auth auth-status
  dot_result 0 "check:" "" --help
  [[ "$output" != *"auth:"* ]] || return 1
  dot_result 0 "check:" "" __complete
  [[ "$output" != *"auth:"* ]] || return 1
  dot_result 0 "" "" __complete auth
  [ -z "$output" ]
  dot_result 2 "unknown command 'auth status'" "" help auth status
  dot_result 2 "unknown command 'auth'" "" auth
  dot_result 2 "unknown command 'auth'" "" auth status
  [ ! -s "$HOME/calls" ]
}
