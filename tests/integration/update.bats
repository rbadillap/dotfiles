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
  ln -s "$(command -v xargs)" "$HOME/bin/xargs"
  cat > "$HOME/bin/git" <<'GIT'
#!/bin/sh
export GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
if [ -f "$HOME/fail" ]; then
  case " $* " in *" $(cat "$HOME/fail") "*) exit 128 ;; esac
fi
case " $* " in
  *" restore --staged "*)
    if [ -f "$HOME/interrupt" ]; then
      /usr/bin/git "$@" || exit 1
      case "$(cat "$HOME/interrupt")" in
        lock) echo busy > "$(/usr/bin/git rev-parse --git-path index).lock" ;;
        edit) rm "$HOME/interrupt"; echo late > config/home/.config/zed/settings.json ;;
      esac
      exit 0
    fi ;;
esac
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
  check="check $(readlink -f "$HOME")/.local/share/dotfiles/live"
  if [[ ${1:-} == fresh ]]; then return; fi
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
  local index before
  before=$(git -C "$live" rev-parse HEAD)
  index=$(git -C "$live" write-tree)
  run isolated "$REPO/bin/dot" update
  [[ "$(git -C "$live" rev-parse HEAD)" == "$before" ]]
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
  echo incoming > "$REPO/$zed"
  publish
  echo incoming > "$live/$zed"
  refuses "doesn't build on"
  [[ "$(cat "$live/$zed")" == incoming ]]
}

@test "live update creates the live copy, follows main and repeats" {
  fixture fresh
  dot_result 0 "created the live copy" "$check" update
  [[ "$(readlink "$live/dot.toml")" == "$REPO/dot.toml" ]]
  echo next > "$REPO/$zed"
  publish
  target=$(git -C "$REPO" rev-parse HEAD)
  git -C "$REPO" switch -q --detach "$base"
  git -C "$REPO" branch -f main "$base"
  git -C "$REPO" switch -q main
  dot_result 0 "moved the live copy" "$check" update
  [[ "$(git -C "$REPO" rev-parse HEAD)" == "$target" ]]
  [[ "$(git -C "$live" rev-parse HEAD)" == "$target" ]]
  [[ "$(cat "$live/$zed")" == next ]]
  dot_result 0 "already at" "$check" update
}

match_zed() {
  fixture
  mkdir -p "$HOME/.config/zed"
  link="$HOME/.config/zed/settings.json"
  ln -s "$live/$zed" "$link"
  echo incoming > "$link"
  touch -t 200101010101 "$link"
  stamp=$(stat -Lf '%i:%m' "$link")
  echo incoming > "$REPO/$zed"
  echo other > "$REPO/other"
  publish
  target=$(git -C "$REPO" rev-parse HEAD)
}

updated() {
  dot_result 0 "moved the live copy" "$check" update
  [[ "$(git -C "$live" rev-parse HEAD)" == "$target" ]]
  [[ -z "$(git -C "$live" status --porcelain)" ]]
  [[ "$(cat "$live/other")" == other ]]
  dot_result 0 "already at" "$check" update
  [[ -L "$link" && "$(cat "$link")" == incoming ]]
  [[ "$(stat -Lf '%i:%m' "$link")" == "$stamp" ]]
}

@test "live update leaves a matching Zed file and a feature branch alone" {
  match_zed
  git -C "$REPO" switch -qc topic "$base"
  echo private > "$REPO/$zed"
  updated
  [[ "$(git -C "$REPO" branch --show-current)" == topic ]]
  [[ "$(git -C "$REPO" rev-parse HEAD)" == "$base" ]]
  [[ "$(cat "$REPO/$zed")" == private ]]
}

@test "live update handles matching literal paths with glob characters and a newline" {
  fixture
  echo incoming > "$live/$unusual"
  echo incoming > "$REPO/$unusual"
  echo other > "$REPO/"$'config/abc with space\nfile'
  publish
  dot_result 0 "moved the live copy" "$check" update
  [[ "$(cat "$live/$unusual")" == incoming ]]
  [[ -z "$(git -C "$live" status --porcelain)" ]]
}

@test "live update preserves an edit made after preparing the index" {
  match_zed
  echo edit > "$HOME/interrupt"
  refuses "live copy"
  [[ "$(cat "$link")" == late ]]
}

@test "live update recovers after a lock interrupts a matching Zed update" {
  match_zed
  echo lock > "$HOME/interrupt"
  lock="$(git -C "$live" rev-parse --git-path index).lock"
  dot_result 1 "staged" "" update
  [[ "$(cat "$lock")" == busy ]]
  [[ "$(git -C "$live" rev-parse HEAD)" == "$base" ]]
  [[ "$(git -C "$live" diff --cached --name-only)" == "$zed" ]]
  [[ "$(git -C "$live" show ":$zed")" == incoming ]]
  [[ "$(stat -Lf '%i:%m' "$link")" == "$stamp" ]]
  # Only the fixture that owns the lock releases it.
  rm "$lock" "$HOME/interrupt"
  refuses staged
  git -C "$live" restore --staged -- "$zed"
  updated
}
