#!/usr/bin/env bats

load ../helpers/setup

# A real clone and detached worktree. Only local Git transport is available.
fixture() {
  export GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
  export GIT_AUTHOR_NAME=Fixture GIT_AUTHOR_EMAIL=fixture@example.invalid
  export GIT_COMMITTER_NAME=Fixture GIT_COMMITTER_EMAIL=fixture@example.invalid
  live="$HOME/.local/share/dotfiles/live"
  zed=config/home/.config/zed/settings.json
  unusual=$'config/[a]* with space\nfile'
  for tool in cut paste xargs; do ln -s "$(command -v "$tool")" "$HOME/bin/$tool"; done
  cat > "$HOME/bin/git" <<'GIT'
#!/bin/sh
export GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
if [ -f "$HOME/fail" ]; then
  case " $* " in *" $(cat "$HOME/fail") "*) exit 128 ;; esac
fi
exec /usr/bin/git "$@"
GIT
  chmod +x "$HOME/bin/git"
  mv "$REPO" "$HOME/staged"
  git init -q --bare -b main "$HOME/origin.git"
  git clone -q "$HOME/origin.git" "$REPO"
  cp -R "$HOME/staged/." "$REPO/"
  cat > "$REPO/src/commands/dot-check" <<'CHECK'
#!/bin/sh
echo "check $DOT_ROOT" >> "$HOME/effects"
CHECK
  echo dot.toml > "$REPO/.gitignore"
  mkdir -p "$REPO/config/home/.config/zed"
  echo original > "$REPO/$zed"
  echo original > "$REPO/$unusual"
  publish
  base=$(git -C "$REPO" rev-parse HEAD)
  mkdir -p "$(dirname "$live")"
  git -C "$REPO" worktree add -q --detach "$live" "$base"
  ln -s "$REPO/dot.toml" "$live/dot.toml"
}

publish() {
  git -C "$REPO" add .
  git -C "$REPO" commit -qm fixture
  git -C "$REPO" push -q origin HEAD:main
}

refuses() {
  local index
  index=$(git -C "$live" write-tree)
  run isolated "$REPO/bin/dot" update
  [[ "$(git -C "$live" rev-parse HEAD)" == "$base" ]]
  [[ "$(git -C "$live" write-tree)" == "$index" ]]
  [[ ! -s "$HOME/effects" ]]
  [[ "$status" == 1 && "$output" == *"$1"* && "$output" != *private* ]]
}

@test "live update protects both versions of a staged addition with spaces" {
  fixture
  file="$live/config/with space.json"
  echo staged > "$file"
  git -C "$live" add config
  echo private > "$file"
  refuses staged
  [[ "$(cat "$file")" == private ]]
}

@test "live update protects staged work even when disk matches HEAD" {
  fixture
  echo staged > "$live/$zed"
  git -C "$live" add config
  echo original > "$live/$zed"
  refuses staged
  [[ "$(cat "$live/$zed")" == original ]]
}

@test "live update keeps matching and unrelated edits together" {
  fixture
  echo incoming > "$REPO/$zed"
  publish
  echo incoming > "$live/$zed"
  echo private > "$live/$unusual"
  refuses "local edits"
  [[ "$(cat "$live/$zed")" == incoming && "$(cat "$live/$unusual")" == private ]]
}

@test "live update refuses staged matches and untracked files" {
  fixture
  echo incoming > "$REPO/$zed"
  publish
  echo incoming > "$live/$zed"
  git -C "$live" add config
  refuses staged
  git -C "$live" restore --staged -- "$zed"
  echo private > "$live/new file"
  refuses untracked
  [[ "$(cat "$live/new file")" == private && "$(cat "$live/$zed")" == incoming ]]
}

@test "live update refuses failed inspections before moving" {
  fixture
  echo incoming > "$REPO/$zed"
  publish
  echo incoming > "$live/$zed"
  for query in status ls-files 'diff --name-only' 'diff --quiet'; do
    echo "$query" > "$HOME/fail"
    refuses unverified
    [[ "$(cat "$live/$zed")" == incoming ]]
  done
}

@test "live update checks ancestry before handling matching edits" {
  fixture
  echo local > "$live/local"
  git -C "$live" add local
  git -C "$live" commit -qm diverged
  base=$(git -C "$live" rev-parse HEAD)
  echo incoming > "$REPO/$zed"
  publish
  echo incoming > "$live/$zed"
  refuses "doesn't build on"
  [[ "$(cat "$live/$zed")" == incoming ]]
}
