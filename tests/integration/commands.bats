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
