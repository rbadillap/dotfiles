load ../helpers/setup

backup_fixture() {
  mock shasum
  ln -s /usr/bin/jq "$HOME/bin/jq"
  ln -s /bin/mv "$HOME/bin/mv"
  record="$HOME/.local/state/dotfiles/dotfiles-dot-toml.sha256"
  doc='{"id":"fixture123","title":"dotfiles: dot.toml","tags":["dotfiles"]}'
  mkdir -p "$(dirname "$record")"
  printf -v old '%064d' 0
  printf -v current '%064d' 1
}

@test "backup checks stay local and preserve missing, changed and matching states" {
  backup_fixture
  rm "$REPO/config/windows.conf"
  : > "$REPO/config/dock.conf"
  dot_result 1 "not backed up" "" check
  echo "$old" > "$record"
  dot_result 1 "changed since" "" check
  echo "$current" > "$record"
  dot_result 0 "✓ dot.toml backup" "" check
  dot_result 0 "✓ dot.toml backup" "" conf backup
  touch "$HOME/bad-hash"
  dot_result 1 "Could not verify" "" check
  dot_result 1 "Could not verify" "" conf backup --force
  [[ "$output" != *"PRIVATE_FIXTURE"* ]]
  [ "$(cat "$record")" = "$current" ]
}

@test "backup refuses invalid and unreadable records even with force" {
  backup_fixture
  rm "$REPO/config/windows.conf"
  : > "$REPO/config/dock.conf"
  mkdir "$record"
  dot_result 1 "Could not verify" "" check
  dot_result 1 "Could not verify" "" conf backup --force
  rmdir "$record"
  echo PRIVATE_FIXTURE > "$record"
  dot_result 1 "Could not verify" "" conf backup
  [[ "$output" != *"PRIVATE_FIXTURE"* ]]
  [ "$(cat "$record")" = PRIVATE_FIXTURE ]
}

@test "backup stops on denial, invalid or ambiguous results without mutating the record" {
  backup_fixture
  mock op
  echo "$old" > "$record"
  touch "$HOME/denied"
  dot_result 1 "Could not verify" "" conf backup
  dot_result 1 "Could not verify" "" conf backup --force
  [[ "$output" != *"PRIVATE_FIXTURE"* ]]
  [ "$(grep -c '^op ' "$HOME/calls")" = 2 ]
  rm "$HOME/denied"
  for list in "[$doc,$doc]" '{}' '[] []' '[{}]' 'PRIVATE_FIXTURE' '[{"title":"dotfiles: dot.toml","id":"untagged"}]'; do
    echo "$list" > "$HOME/list"
    dot_result 1 "Could not verify" "" conf backup --force
    [[ "$output" != *"PRIVATE_FIXTURE"* ]]
    [ "$(cat "$record")" = "$old" ]
  done
}

@test "backup creates once on confirmed absence and records only successful uploads" {
  backup_fixture
  mock op
  echo '[]' > "$HOME/list"
  touch "$HOME/refuse"
  dot_result 1 "failed" create conf backup
  [ ! -e "$record" ]
  rm "$HOME/refuse"
  dot_result 0 "backed up" create conf backup
  [ "$(cat "$record")" = "$current" ]
  dot_result 0 "✓ dot.toml backup" "" conf backup
  [ "$(grep -c '^op document list' "$HOME/calls")" = 2 ]
}

@test "backup targets the verified ID and force overrides only the first overwrite guard" {
  backup_fixture
  mock op
  echo "[$doc]" > "$HOME/list"
  dot_result 1 "Restore it first" "" conf backup
  [ ! -e "$record" ]
  dot_result 0 "backed up" edit conf backup --force
  echo "$old" > "$record"
  touch "$HOME/refuse"
  dot_result 1 "failed" edit conf backup
  [ "$(cat "$record")" = "$old" ]
  rm "$HOME/refuse"
  dot_result 0 "backed up" edit conf backup
  [ "$(cat "$record")" = "$current" ]
}
