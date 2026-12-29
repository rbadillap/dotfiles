load ../helpers/setup

# Exercise the bootstrap script with a disposable terminal, tool paths and
# repository. The Git subprocess is restricted to local file transport.
installer() {
  local script="$BATS_TEST_DIRNAME/../../install.sh" tool
  [[ -f "$script" && ! -L "$script" ]]
  mock brew open op id stty dd defaults
  for tool in xargs uname mv chmod shasum; do ln -s "$(command -v "$tool")" "$HOME/bin/$tool"; done
  ln -s "$HOME/bin/brew" "$HOME/brew/bin/brew"
  touch "$HOME/tty" "$HOME/clt-git"
  chmod +x "$HOME/clt-git"
  # shellcheck disable=SC2016
  sed -e 's|^BREW=.*|BREW=$HOME/brew/bin/brew|' \
      -e 's|^CLT_GIT=.*|CLT_GIT=$HOME/clt-git|' \
      -e 's|/dev/tty|"$HOME/tty"|g' -e 's|/bin/bash|"$HOME/guards/bash"|g' "$script" > "$HOME/install"
  ln -s ../system "$HOME/guards/bash"
  cat > "$HOME/bin/git" <<'GIT'
#!/bin/sh
export GIT_ALLOW_PROTOCOL=file GIT_CONFIG_NOSYSTEM=1
case " $* " in
  *" remote get-url "*) exec /usr/bin/git "$@" ;;
esac
exec /usr/bin/git -c "url.file://$HOME/origin.git.insteadOf=https://github.com/example/dotfiles.git" "$@"
GIT
  chmod +x "$HOME/bin/git"
  export GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
  export GIT_AUTHOR_NAME=Fixture GIT_AUTHOR_EMAIL=fixture@example.invalid
  export GIT_COMMITTER_NAME=Fixture GIT_COMMITTER_EMAIL=fixture@example.invalid
  cp "$REPO/dot.toml" "$HOME/document"
  rm "$REPO/dot.toml" "$REPO/config/windows.conf"
  echo 'dot.toml*' > "$REPO/.gitignore"
  cat > "$REPO/src/commands/dot-apply" <<'APPLY'
#!/bin/sh
echo 'unexpected apply' >> "$HOME/unexpected"
exit 99
APPLY
  git -C "$REPO" init -q -b main
  git -C "$REPO" add .
  git -C "$REPO" commit -qm fixture
  git clone -q --bare "$REPO" "$HOME/origin.git"
  work="$HOME/code/example/dotfiles"
  live="$HOME/.local/share/dotfiles/live"
  record="$HOME/.local/state/dotfiles/dotfiles-dot-toml.sha256"
  echo yry > "$HOME/keys"
}

bootstrap() {
  run isolated DOTFILES_REPO=example/dotfiles /bin/sh "$HOME/install" "$@"
  guard
}

@test "installer restore preserves a previous record when checksum calculation fails" {
  installer
  mkdir -p "$(dirname "$record")"
  printf '%064d\n' 1 > "$record"
  cp "$record" previous
  rm "$HOME/bin/shasum"
  mock shasum
  touch "$HOME/bad-hash"
  bootstrap --no-apply
  cmp previous "$record"
  [[ "$status" == 1 && "$output" == *checksum* && "$output" != *PRIVATE_FIXTURE* ]]
  [[ ! -e "$work/dot.toml" && ! -e "$live" ]]
}

@test "installer restores through dot and checks the resulting live copy" {
  installer
  bootstrap --no-apply
  [[ "$status" == 0 && "$output" == *"✓ dot.toml backup"* && "$output" == *"/bin/dot conf restore"* ]]
  cmp "$HOME/document" "$work/dot.toml"
  [[ "$live/dot.toml" -ef "$work/dot.toml" && -L "$live/dot.toml" ]]
  [[ "$(cat "$record")" == "$(shasum -a 256 < "$work/dot.toml" | cut -d' ' -f1)" ]]
  [[ "$(grep -c '^op document get ' "$HOME/calls")" == 1 ]]
}

@test "installer stops on denied or malformed backups without starting the wizard" {
  installer
  touch "$HOME/denied"
  bootstrap --no-apply
  [[ "$status" == 1 && "$output" == *"couldn't read"* && "$output" != *PRIVATE_FIXTURE* ]]
  [[ ! -e "$work/dot.toml" && ! -e "$live" ]]
  rm "$HOME/denied"
  echo yry > "$HOME/keys"
  echo PRIVATE_FIXTURE > "$HOME/document"
  bootstrap --no-apply
  [[ "$status" == 1 && "$output" == *"valid"* && "$output" != *PRIVATE_FIXTURE* ]]
  [[ ! -e "$work/dot.toml" && ! -e "$record" ]]
}

@test "installer noninteractive run stops for missing values and resumes after provisioning" {
  installer
  bootstrap --yes --no-apply
  [[ "$status" == 1 && "$output" == *"dot.toml.example"* && "$output" != *"==> Done"* ]]
  [[ -d "$work/.git" && ! -e "$work/dot.toml" && ! -e "$live" ]]
  cp "$HOME/document" "$work/dot.toml"
  bootstrap --yes --no-apply
  [[ "$status" == 0 && "$output" == *"Stopped before applying"* ]]
  [[ -L "$live/dot.toml" && "$live/dot.toml" -ef "$work/dot.toml" ]]
  run grep '^op ' "$HOME/calls"
  [[ "$status" == 1 ]]
}
