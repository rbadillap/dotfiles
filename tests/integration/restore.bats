load ../helpers/setup

restore_fixture() {
  mock op
  for tool in mv chmod shasum; do ln -s "$(command -v "$tool")" "$HOME/bin/$tool"; done
  conf="$REPO/dot.toml"
  record="$HOME/.local/state/dotfiles/dotfiles-dot-toml.sha256"
  mkdir -p "$(dirname "$record")"
  echo 'hostname = "example"' > "$HOME/document"
  rm "$REPO/config/windows.conf"
  : > "$REPO/config/dock.conf"
  shasum -a 256 < "$conf" | cut -d' ' -f1 > "$record"
  cp "$record" previous
}

@test "restore rejects failed or malformed checksums before publishing anything" {
  restore_fixture
  rm "$HOME/bin/shasum"
  mock shasum
  touch "$HOME/bad-hash"
  run isolated "$REPO/bin/dot" conf restore --force
  cmp previous "$record"
  cmp "$FIXTURES/settings.toml" "$conf"
  [[ "$status" == 1 && "$output" == *checksum* && "$output" != *PRIVATE_FIXTURE* ]] || return 1
  rm "$HOME/bad-hash"
  for hash in '' 'PRIVATE_FIXTURE' "$(cat previous) extra"; do
    echo "$hash" > "$HOME/hash-output"
    dot_result 1 "checksum" "" conf restore --force
    [[ "$output" != *PRIVATE_FIXTURE* ]]
    cmp previous "$record"
    cmp "$FIXTURES/settings.toml" "$conf"
  done
}

@test "restore protects local values on missing, denied, invalid or conflicting downloads" {
  restore_fixture
  dot_result 1 "differs" "" conf restore
  touch "$HOME/denied"
  dot_result 1 "couldn't read" "" conf restore --force
  [[ "$output" != *PRIVATE_FIXTURE* ]]
  rm "$HOME/denied" "$HOME/document"
  dot_result 1 "couldn't read" "" conf restore --force
  for bad in 'PRIVATE_FIXTURE' '' '# empty'; do
    echo "$bad" > "$HOME/document"
    dot_result 1 "valid" "" conf restore --force
    [[ "$output" != *PRIVATE_FIXTURE* ]]
  done
  cmp "$FIXTURES/settings.toml" "$conf"
  cmp previous "$record"
  run find "$REPO" -name 'dot.toml.restore.*' -o -name 'dot.toml.before-restore.*'
  [[ -z "$output" ]]
}

@test "restore through the live link keeps a private previous copy and a usable record" {
  restore_fixture
  mv "$conf" "$HOME/working.toml"
  ln -s "$HOME/working.toml" "$conf"
  dot_result 0 "restored dot.toml" "" conf restore --force
  [[ "$(readlink "$conf")" == "$HOME/working.toml" ]]
  cmp "$HOME/document" "$HOME/working.toml"
  saved=("$HOME"/working.toml.before-restore.*)
  cmp "$FIXTURES/settings.toml" "${saved[0]}"
  [[ "$(stat -f %Lp "${saved[0]}")" == 600 ]]
  dot_result 0 "✓ dot.toml backup" "" check
  touch -t 200101010000 "$conf" "$record" stamp
  dot_result 0 "already matches" "" conf restore
  [[ ! "$conf" -nt stamp && ! "$record" -nt stamp ]] || return 1
  echo 'other = "edit"' >> "$conf"
  dot_result 1 "changed since" "" check
}

@test "restore repairs an empty legacy record but refuses a linked record" {
  restore_fixture
  rm "$conf"
  : > "$record"
  dot_result 0 "restored dot.toml" "" conf restore
  dot_result 0 "✓ dot.toml backup" "" check
  mv "$record" "$HOME/original"
  ln -s "$HOME/original" "$record"
  dot_result 1 "record" "" conf restore
  [[ -L "$record" ]]
}

@test "restore retries a failed record replacement without replacing the configuration again" {
  restore_fixture
  rm "$HOME/bin/mv"
  cat > "$HOME/bin/mv" <<'MV'
#!/bin/sh
case $3 in *.sha256) exit 1 ;; esac
exec /bin/mv "$@"
MV
  chmod +x "$HOME/bin/mv"
  dot_result 1 "retry dot conf restore without --force" "" conf restore --force
  cmp "$HOME/document" "$conf"
  cmp previous "$record"
  saved=("$conf".before-restore.*)
  cmp "$FIXTURES/settings.toml" "${saved[0]}"
  dot_result 1 "changed since" "" check
  rm "$HOME/bin/mv"
  ln -s /bin/mv "$HOME/bin/mv"
  touch -t 200101010000 "$conf" stamp
  dot_result 0 "already matches" "" conf restore
  [[ ! "$conf" -nt stamp ]]
  dot_result 0 "✓ dot.toml backup" "" check
  saved=("$conf".before-restore.*)
  [[ "${#saved[@]}" == 1 ]]
}
