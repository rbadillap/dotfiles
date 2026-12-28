load ../helpers/setup

git_fixture() {
  # Restrict Git to local config operations in the disposable home.
  cat > "$HOME/bin/git" <<'SCRIPT'
#!/bin/sh
set -eu
case "$1 $2" in
  "config --global"|"config --file=$HOME/.config/git/identities/"*) ;;
  *) echo unexpected-git >> "$HOME/unexpected"; exit 99 ;;
esac
export GIT_CONFIG_NOSYSTEM=1
case $3 in
  --*)
    if [ -f "$HOME/deny" ] && [ "$(cat "$HOME/deny")" = "${4:-$3}" ]; then
      echo PRIVATE_FIXTURE >&2; exit 3
    fi ;;
  *) echo "write $3" >> "$HOME/effects" ;;
esac
exec /usr/bin/git "$@"
SCRIPT
  chmod +x "$HOME/bin/git"
}

@test "Git distinguishes a missing key, an empty value and a failed read" {
  git_fixture
  dot_result 1 "(unset)" "" check git name Example
  dot_result 0 "user.name" "write user.name" apply git name Example
  dot_result 0 "✓ git name" "" apply git name Example
  printf '[user]\n name =\n' > "$HOME/.gitconfig"
  dot_result 1 "user.name" "" check git name Example
  [[ "$output" != *"(unset)"* ]]
  echo user.name > "$HOME/deny"
  dot_result 1 "Could not verify" "" apply git name Example
  [[ "$output" != *"PRIVATE_FIXTURE"* ]]
  printf '[invalid PRIVATE_FIXTURE\n' > "$HOME/.gitconfig"
  rm "$HOME/deny"
  dot_result 1 "Could not verify" "" apply git name Example
  [[ "$output" != *"PRIVATE_FIXTURE"* ]]
}

@test "Git skips an identity when include or signing inspection fails" {
  git_fixture
  printf '[includeIf "gitdir:%s/a/"]\n path = elsewhere\n' "$HOME" > "$HOME/.gitconfig"
  for key in "includeif.gitdir:$HOME/a/.path" user.signingkey user.email; do
    echo "$key" > "$HOME/deny"
    dot_result 1 "Could not verify" "" apply git identity "$HOME/work" Test test@example.com
    [ ! -e "$HOME/.config" ]
  done
}

@test "Git protects per-file configuration and detects identity collisions" {
  git_fixture
  dot_result 0 "user.name" "write user.name
write user.email
write includeIf.gitdir:$HOME/team-a/.path" apply git identity "$HOME/team-a" Test test@example.com
  dot_result 0 "✓ git identity" "" apply git identity "$HOME/team-a" Test test@example.com
  dot_result 1 "share" "" apply git identity "$HOME/team_a" Other other@example.com
  echo '[invalid PRIVATE_FIXTURE' > "$HOME/.config/git/identities/team-a"
  dot_result 1 "Could not verify" "" apply git identity "$HOME/team-a" Other other@example.com
  [[ "$output" != *"PRIVATE_FIXTURE"* ]]
}

@test "Git checks all signing prerequisites before writing" {
  git_fixture
  mock ssh-add
  printf '[user]\n email = test@example.com\n' > "$HOME/.gitconfig"
  echo tag.gpgsign > "$HOME/deny"
  dot_result 1 "Could not verify" "" apply git signing-key fixture
  [ ! -e "$HOME/.config" ]
  rm "$HOME/deny"
  mkdir -p "$HOME/.config/git/allowed_signers"
  dot_result 1 "Could not verify" "" apply git signing-key fixture
}

@test "Git can configure signing once in an isolated home" {
  git_fixture
  mock ssh-add chmod
  printf '[user]\n email = test@example.com\n' > "$HOME/.gitconfig"
  dot_result 0 "user.signingkey" "write gpg.format
write gpg.ssh.program
write user.signingkey
write commit.gpgsign
write tag.gpgsign
write gpg.ssh.allowedSignersFile
signers" apply git signing-key fixture
  dot_result 0 "✓ git signing-key" "" apply git signing-key fixture
  grep -qxF 'test@example.com ssh-ed25519 TESTPUBLIC' "$HOME/.config/git/allowed_signers"
}
