load ../helpers/setup

# Exercise the bootstrap script with a disposable terminal, tool paths and
# repository. The Git subprocess is restricted to local file transport.
installer() {
  local script="$BATS_TEST_DIRNAME/../../install.sh" tool
  [[ -f "$script" && ! -L "$script" ]] || return 1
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
  *" fetch "*) if [ -f "$HOME/interrupt" ]; then exit 1; fi ;;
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
if [ -f "$HOME/allow-apply" ]; then
  echo apply >> "$HOME/effects"
  exit 0
fi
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
  local expected=$1
  shift
  run isolated DOTFILES_REPO=example/dotfiles /bin/sh "$HOME/install" "$@"
  guard
  [[ "$status" == "$expected" ]] || { echo "install.sh $*: expected exit $expected, got $status"; return 1; }
}

@test "installer restore preserves a previous record when checksum calculation fails" {
  installer
  mkdir -p "$(dirname "$record")"
  printf '%064d\n' 1 > "$record"
  cp "$record" previous
  rm "$HOME/bin/shasum"
  mock shasum
  touch "$HOME/bad-hash"
  bootstrap 1 --no-apply
  cmp previous "$record"
  [[ "$output" == *checksum* && "$output" != *PRIVATE_FIXTURE* ]] || return 1
  [[ ! -e "$work/dot.toml" && ! -e "$live" ]] || return 1
}

@test "installer restores through dot and checks the resulting live copy" {
  installer
  bootstrap 0 --no-apply
  [[ "$output" == *"✓ dot.toml backup"* && "$output" == *"/bin/dot conf restore"* ]] || return 1
  cmp "$HOME/document" "$work/dot.toml"
  [[ "$live/dot.toml" -ef "$work/dot.toml" && -L "$live/dot.toml" ]] || return 1
  [[ "$(cat "$record")" == "$(shasum -a 256 < "$work/dot.toml" | cut -d' ' -f1)" ]]
  [[ "$(grep -c '^op document get ' "$HOME/calls")" == 1 ]]
}

@test "installer stops on denied or malformed backups without starting the wizard" {
  installer
  touch "$HOME/denied"
  bootstrap 1 --no-apply
  [[ "$output" == *"couldn't read"* && "$output" != *PRIVATE_FIXTURE* ]] || return 1
  [[ ! -e "$work/dot.toml" && ! -e "$live" ]] || return 1
  rm "$HOME/denied"
  echo yry > "$HOME/keys"
  echo PRIVATE_FIXTURE > "$HOME/document"
  bootstrap 1 --no-apply
  [[ "$output" == *"valid"* && "$output" != *PRIVATE_FIXTURE* ]] || return 1
  [[ ! -e "$work/dot.toml" && ! -e "$record" ]] || return 1
}

@test "installer noninteractive run stops for missing values and resumes after provisioning" {
  installer
  bootstrap 1 --yes --no-apply
  [[ "$output" == *"dot.toml.example"* && "$output" != *"==> Done"* ]] || return 1
  [[ -d "$work/.git" && ! -e "$work/dot.toml" && ! -e "$live" ]] || return 1
  cp "$HOME/document" "$work/dot.toml"
  bootstrap 0 --yes --no-apply
  [[ "$output" == *"Stopped before applying"* ]]
  [[ -L "$live/dot.toml" && "$live/dot.toml" -ef "$work/dot.toml" ]] || return 1
  run grep '^op ' "$HOME/calls"
  [[ "$status" == 1 ]]
}

@test "installer dry run and missing prerequisites stop before cloning" {
  installer
  rm "$HOME/clt-git"
  bootstrap 1 --yes --no-apply
  [[ "$output" == *"Command Line Tools are missing"* ]]
  [[ ! -e "$work" && ! -e "$live" ]] || return 1
  rm "$HOME/brew/bin/brew" "$HOME/tty"
  : > "$HOME/calls"
  bootstrap 0 --dry-run
  [[ "$output" == *"Dry run"* && "$(cat "$HOME/calls")" == 'id -u' ]] || return 1
  bootstrap 1
  [[ "$output" == *"No terminal"* && ! -e "$work" ]] || return 1
  mock sudo
  bootstrap 1 --yes --no-apply
  [[ "$output" == *"needs sudo"* && ! -e "$work" ]] || return 1
}

@test "installer resumes after an interrupted live update without applying or restoring twice" {
  installer
  touch "$HOME/interrupt"
  bootstrap 1 --no-apply
  [[ "$output" == *"couldn't fetch"* && "$output" != *"==> Done"* ]] || return 1
  [[ ! -e "$live" ]]
  cmp "$HOME/document" "$work/dot.toml"
  bootstrap 1 --yes
  [[ "$output" != *"==> Applying"* ]]
  rm "$HOME/interrupt"
  touch -t 200101010000 "$work/dot.toml" "$record" stamp
  bootstrap 0 --yes --no-apply
  [[ "$output" == *"✓ dot.toml backup"* ]]
  [[ -L "$live/dot.toml" && "$live/dot.toml" -ef "$work/dot.toml" ]] || return 1
  inode=$(stat -f %i "$live/dot.toml")
  bootstrap 0 --yes --no-apply
  [[ "$output" == *"already at"* && "$output" == *"✓ dot.toml backup"* ]] || return 1
  [[ "$(stat -f %i "$live/dot.toml")" == "$inode" ]]
  [[ ! "$work/dot.toml" -nt stamp && ! "$record" -nt stamp ]] || return 1
  [[ "$(grep -c '^op document get ' "$HOME/calls")" == 1 ]]
}

@test "installer cancellation leaves values absent and lets the user retry" {
  installer
  echo yrn > "$HOME/keys"
  bootstrap 1 --no-apply
  [[ "$output" == *"Restore cancelled"* ]]
  [[ ! -e "$work/dot.toml" && ! -e "$record" && ! -e "$live" ]] || return 1
  echo yry > "$HOME/keys"
  bootstrap 0 --no-apply
  [[ "$output" == *"✓ dot.toml backup"* ]]
  [[ "$(grep -c '^op document get ' "$HOME/calls")" == 1 ]]
}

@test "installer offers apply only after a completed check with differences" {
  installer
  bootstrap 1 --yes --no-apply
  echo 'PRIVATE_FIXTURE' > "$work/dot.toml"
  bootstrap 1 --yes
  [[ "$output" != *"==> Applying"* && ! -s "$HOME/effects" ]] || return 1
  cp "$HOME/document" "$work/dot.toml"
  touch "$HOME/allow-apply"
  bootstrap 0 --yes
  [[ "$output" == *"not backed up"* && "$(cat "$HOME/effects")" == apply ]] || return 1
}
