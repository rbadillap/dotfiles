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

  dot_result 0 "block updated" "" apply example block new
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

@test "literal markers resize one bracketed tile in place, preserving links, mode and final bytes" {
  local name='[cmd+opt+left]'
  printf 'before\n# >>> %s\ncmd+opt+left 0 25\n# <<< %s\nafter' "$name" "$name" > original
  cp original target
  chmod 600 target
  ln target hard
  ln -s "$PWD/target" "$HOME/shared"
  mark_file
  dot_result 1 "block outdated" "" check example marker "$name" "" "cmd+opt+left 0 30"
  unchanged original
  dot_result 0 "block updated" "" apply example marker "$name" "" "cmd+opt+left 0 30"
  printf 'before\n# >>> %s\ncmd+opt+left 0 30\n# <<< %s\nafter' "$name" "$name" > expected
  [[ -L "$HOME/shared" && target -ef hard && $(stat -f %Lp target) == 600 ]]
  mark_file
  dot_result 0 "✓ example marker" "" check example marker "$name" "" "cmd+opt+left 0 30"
  dot_result 0 "✓ example marker" "" apply example marker "$name" "" "cmd+opt+left 0 30"
  unchanged expected
}

@test "literal markers ignore longer names and embedded copies" {
  printf '%s\n' '# >>> example-long' 'prefix # >>> example' new '# <<< example-long' > "$HOME/shared"
  cp "$HOME/shared" expected
  printf '%s\n' '# >>> example' new '# <<< example' >> expected
  dot_result 1 "block missing" "" check example block new
  dot_result 0 "block added" "" apply example block new
  diff -u expected "$HOME/shared"
}

@test "literal markers support AWS, shell and legacy agent descriptions and punctuation" {
  for topic in aws shell op punctuation; do
    case $topic in
      aws|shell) name=dotfiles ;;
      op) name='example agent token' ;;
      punctuation) name='[a+b].*?' ;;
    esac
    printf 'before\n# >>> %s: previous\nold\n# <<< %s\nafter\n' "$name" "$name" > "$HOME/shared"
    desc=": managed by dot apply $topic"
    dot_result 0 "block updated" "" apply example marker "$name" "$desc" synthetic
    printf 'before\n# >>> %s%s\nsynthetic\n# <<< %s\nafter\n' "$name" "$desc" "$name" > expected
    diff -u expected "$HOME/shared"
    dot_result 0 "✓ example marker" "" check example marker "$name" "$desc" synthetic
  done
}
