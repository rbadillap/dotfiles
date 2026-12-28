load ../helpers/setup

# Backdate the file so even a byte-for-byte rewrite is observable on fast runs.
mark_file() {
  touch -t 200101010000 "$HOME/shared" "$HOME/stamp"
}

unchanged() {
  cmp "$1" "$HOME/shared"
  [[ ! "$HOME/shared" -nt "$HOME/stamp" ]]
}

@test "apply replaces only the owned block and leaves a matching file untouched" {
  cp "$FIXTURES/shared" "$HOME/shared"
  mark_file
  dot_result 1 "block outdated" "" check example block new
  unchanged "$FIXTURES/shared"

  mock chmod
  dot_result 0 "block updated" "chmod 644 shared" apply example block new
  diff -u "$FIXTURES/updated" "$HOME/shared"
  mark_file
  dot_result 0 "✓ example block new" "" apply example block new
  unchanged "$FIXTURES/updated"
}

@test "check and apply refuse stray, repeated and unclosed markers without rewriting" {
  for markers in '# <<< example' $'# >>> example\n# <<< example\n# >>> example\n# <<< example' '# >>> example'; do
    printf 'before\n%s\nafter\n' "$markers" > original
    cp original "$HOME/shared"
    mark_file
    for mode in check apply; do
      dot_result 1 'its "# >>> example" block is unclosed, repeated or has a stray end marker' "" "$mode" example block new
      unchanged original
    done
  done
}
