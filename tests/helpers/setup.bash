# Bats owns BATS_TEST_TMPDIR and removes it even when an assertion fails.
setup() {
  local tests="$BATS_TEST_DIRNAME/.." file tool
  FIXTURES="$tests/fixtures"
  REPO="$BATS_TEST_TMPDIR/repo"
  export HOME="$BATS_TEST_TMPDIR/home" TMPDIR="$BATS_TEST_TMPDIR/tmp"
  mkdir -p "$HOME/bin" "$HOME/guards" "$HOME/brew/bin" "$TMPDIR" "$BATS_TEST_TMPDIR/work" \
    "$REPO/bin" "$REPO/config" "$REPO/src/"{commands,lib,settings}

  # Stage only known inputs. Never copy the checkout or dereference a link.
  cd "$tests/.." || return 1
  for file in bin src src/{commands,lib,settings} tests tests/{fixtures,mocks} \
              bin/dot src/commands/dot-{conf-backup,conf-restore,check,apply,update,help,__complete} src/lib/tiles.awk src/lib/{shquote,conf,defaults,scutil,file,gitconfig,hammerspoon,keys,link,live,output,run}.sh \
              src/lib/{brew,varlock,op,gh,ssh}.sh src/settings/{zed,ssh,shell,varlock,brew,containers,system,git,dock,gh,github,hammerspoon,mise,op,windows}.sh tests/fixtures/* tests/mocks/system \
              config config/shell config/shell/op.zsh config/shell/isolated config/shell/isolated/op.zsh \
              config/windows.conf config/home config/home/.hammerspoon config/home/.hammerspoon/*.lua; do
    if [[ -L "$file" ]]; then echo "Refusing symlink: $file"; return 1; fi
  done
  cp src/commands/dot-{conf-backup,conf-restore,check,apply,update,help,__complete} "$REPO/src/commands"
  cp src/lib/tiles.awk src/lib/{shquote,conf,defaults,scutil,file,gitconfig,hammerspoon,keys,link,live,output,run}.sh "$REPO/src/lib"
  cp src/settings/{zed,ssh,shell,varlock,brew,containers,system,git,dock,gh,github,hammerspoon,mise,op,windows}.sh "$FIXTURES/example.sh" "$REPO/src/settings"
  cp src/settings/op.sh "$REPO/src/settings"
  cp src/lib/ssh.sh "$REPO/src/lib"
  # Simulate a terminal in explicit fixture cases. Keep agent detection intact.
  # shellcheck disable=SC2016
  sed 's|\[ -t 0 \]|[ -f "$HOME/terminal" ]|; s|\[ -t 2 \]|false|' src/lib/gh.sh > "$REPO/src/lib/gh.sh"
  sed 's|/usr/bin/jq |jq |g' src/lib/op.sh > "$REPO/src/lib/op.sh"
  # Keep Homebrew's fallback and metadata lookup inside the fixture.
  # shellcheck disable=SC2016
  sed 's|/opt/homebrew/bin|$HOME/brew/bin|g; s|/usr/bin/jq|jq|g' src/lib/brew.sh > "$REPO/src/lib/brew.sh"
  sed 's|/usr/bin/jq |jq |g' src/lib/varlock.sh > "$REPO/src/lib/varlock.sh"
  cp "$FIXTURES/settings.toml" "$REPO/dot.toml"
  cp "$FIXTURES/dock.conf" "$REPO/config"
  mkdir -p "$REPO/config/shell/isolated"
  cp config/shell/op.zsh "$REPO/config/shell"
  cp config/shell/isolated/op.zsh "$REPO/config/shell/isolated"
  cp config/windows.conf "$REPO/config"
  mkdir -p "$REPO/config/home/.hammerspoon"
  cp config/home/.hammerspoon/*.lua "$REPO/config/home/.hammerspoon"

  # Exercise the dispatcher's Homebrew logic with a real, empty stand-in directory.
  # shellcheck disable=SC2016 # Expand HOME in the staged script.
  sed 's|/opt/homebrew/bin|$HOME/brew/bin|g' bin/dot > "$REPO/bin/dot"
  chmod +x "$REPO/bin/dot"
  if grep -En '(^|[^[:alnum:]_$}])/(usr|opt|s?bin)/' "$REPO/bin/dot" "$REPO"/src/*/* | grep -v ':#!/bin/sh$'; then
    echo "Review absolute paths before staging this code"
    return 1
  fi

  # Only these host utilities are reachable from dot. Guards precede any decoy.
  for tool in awk basename cat cmp cp cut date stat dirname grep head ln ls mkdir mktemp readlink rm sed tail tr; do
    ln -s "$(command -v "$tool")" "$HOME/bin/$tool"
  done
  cp tests/mocks/system "$HOME/system"
  [[ -x "$HOME/system" ]] || { echo "tests/mocks/system must be executable"; return 1; }
  for tool in mv shasum defaults plutil chmod killall pgrep sleep mise sudo security op brew open curl \
              ssh ssh-add id git gh vercel varlock jq wget scutil launchctl osascript; do
    ln -s ../system "$HOME/guards/$tool"
  done
  echo 1 > "$HOME/autohide"
  : > "$HOME/calls"
  : > "$HOME/effects"
  : > "$HOME/unexpected"
  cd "$BATS_TEST_TMPDIR/work" || return 1
}

mock() {
  local tool
  for tool do ln -s ../system "$HOME/bin/$tool"; done
}

isolated() {
  /usr/bin/env -i HOME="$HOME" TMPDIR="$TMPDIR" PATH="$HOME/bin:$HOME/guards:$HOME/brew/bin" \
    "$@" </dev/null
}

# Fail even when dot ignored the tool's exit status or redirected its output.
guard() {
  if [[ -s "$HOME/unexpected" ]]; then
    cat "$HOME/unexpected" >&2
    return 1
  fi
}

teardown() {
  guard
}

# Expect one CLI result and the complete list of mutations for that invocation.
dot_result() {
  local code=$1 message=$2 effects=$3
  shift 3
  : > "$HOME/effects"
  run isolated "$REPO/bin/dot" "$@"
  guard
  # shellcheck disable=SC2154 # Bats run sets status.
  [[ "$status" == "$code" ]] || { echo "dot $*: expected exit $code, got $status"; return 1; }
  # shellcheck disable=SC2154 # Bats run sets output.
  [[ "$output" == *"$message"* ]] || { echo "dot $*: expected '$message'"; return 1; }
  diff -u <(if [[ -n "$effects" ]]; then echo "$effects"; fi) "$HOME/effects"
}
