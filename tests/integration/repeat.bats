load ../helpers/setup

desktop() {
  mock git mv chmod defaults scutil plutil sudo killall pgrep sleep
  live="$HOME/.local/share/dotfiles/live"
  src="$live/config/home/.config/zed/settings.json"
  zed="$HOME/.config/zed/settings.json"
  mkdir -p "$(dirname "$src")" "$(dirname "$zed")" "$HOME/.ssh"
  touch "$live/.git"
  echo managed > "$src"
  echo 'zed settings linked' > "$REPO/config/zed.conf"
  echo 'ssh agent 1password' > "$REPO/config/ssh.conf"
  cat > "$REPO/config/mixed.conf" <<'CONF'
shell init zsh
ssh agent 1password
system hostname test-mac
dock visibility hidden
CONF
  echo 0 > "$HOME/autohide"
}

@test "scoped Zed repair keeps the original once and leaves unrelated drift alone" {
  desktop
  echo PRIVATE_FIXTURE > "$zed"
  chmod 600 "$zed"
  dot_result 1 "~ zed settings linked" "" check zed
  [[ ! -L "$zed" && ! -e "$zed.backup" ]]
  dot_result 0 "kept the previous file" "backup zed" apply zed
  [[ "$(readlink "$zed")" == "$src" ]]
  inode=$(stat -f %i "$zed")
  dot_result 0 "✓ zed settings linked" "" check zed
  dot_result 0 "✓ zed settings linked" "" apply zed
  [[ "$(stat -f %i "$zed")" == "$inode" && "$(cat "$zed")" == managed ]]
  [[ "$(stat -f %Lp "$zed.backup")" == 600 && "$(cat "$zed.backup")" == PRIVATE_FIXTURE ]]
  [[ ! -e "$HOME/.zshrc" && ! -e "$HOME/.ssh/config" && "$(cat "$HOME/autohide")" == 0 ]]
  run grep -E '^(scutil|sudo|defaults|killall|op) ' "$HOME/calls"
  [[ "$status" == 1 ]]
}

@test "mixed settings preserve manual lines and need sudo and a Dock restart only once" {
  desktop
  touch "$HOME/absent"
  rc="$HOME/.zshrc"
  ssh="$HOME/.ssh/config"
  echo 'export LOCAL=PRIVATE_FIXTURE' > "$rc"
  echo 'Host manual' > "$ssh"
  chmod 600 "$rc" "$ssh"
  dot_result 1 "~ system hostname" "" check mixed
  [[ "$output" != *PRIVATE_FIXTURE* && "$(cat "$ssh")" == 'Host manual' ]]
  [[ "$(cat "$rc")" == 'export LOCAL=PRIVATE_FIXTURE' ]]
  dot_result 0 "Restarted Dock" "chmod ssh
scutil --set ComputerName test-mac
scutil --set HostName test-mac
defaults write com.apple.dock autohide -bool true
killall Dock" apply mixed
  [[ "$output" != *PRIVATE_FIXTURE* ]]
  grep -Fx 'export LOCAL=PRIVATE_FIXTURE' "$rc"
  grep -Fx 'Host manual' "$ssh"
  grep -F 'IdentityAgent' "$ssh"
  grep -F 'init zsh' "$rc"
  cp "$rc" saved-rc
  cp "$ssh" saved-ssh
  touch -t 200101010000 "$rc" "$ssh" stamp
  dot_result 0 "✓ system hostname" "" check mixed
  dot_result 0 "✓ dock visibility" "" apply mixed
  cmp saved-rc "$rc"
  cmp saved-ssh "$ssh"
  for file in "$rc" "$ssh"; do
    [[ ! "$file" -nt stamp && "$(stat -f %Lp "$file")" == 600 ]]
  done
}

@test "failed Zed link inspection preserves the link and allows independent changes" {
  desktop
  ln -s "$HOME/custom" "$zed"
  rm "$HOME/bin/readlink"
  cat > "$HOME/bin/readlink" <<'SCRIPT'
#!/bin/sh
if [ "$1" = "$HOME/.config/zed/settings.json" ]; then echo PRIVATE_FIXTURE >&2; exit 1; fi
exec /usr/bin/readlink "$@"
SCRIPT
  chmod +x "$HOME/bin/readlink"
  echo 'dock visibility hidden' >> "$REPO/config/zed.conf"
  dot_result 1 "? Cannot inspect link" "defaults write com.apple.dock autohide -bool true
killall Dock" apply zed
  [[ "$(readlink "$zed")" == "$HOME/custom" && "$output" != *PRIVATE_FIXTURE* ]]
  dot_result 1 "? Cannot inspect link" "" check zed
  [[ "$output" == *"✓ dock visibility"* && "$output" != *PRIVATE_FIXTURE* ]]
}

@test "an unresolved SSH config link never creates a file through the link" {
  desktop
  ln -s "$HOME/missing" "$HOME/.ssh/config"
  dot_result 1 "? Cannot inspect file block" "" apply ssh
  [[ -L "$HOME/.ssh/config" && ! -e "$HOME/missing" ]]
  dot_result 1 "? Cannot inspect file block" "" check ssh
}

@test "failed SSH block inspection keeps a readable prefix unchanged" {
  desktop
  echo 'Host manual' > "$HOME/.ssh/config"
  chmod 600 "$HOME/.ssh/config"
  rm "$HOME/bin/awk"
  cat > "$HOME/bin/awk" <<'SCRIPT'
#!/bin/sh
if [ -n "${FB_CONTENT:-}" ]; then
  echo missing
  echo PRIVATE_FIXTURE >&2
  exit 2
fi
exec /usr/bin/awk "$@"
SCRIPT
  chmod +x "$HOME/bin/awk"
  for mode in check apply; do
    dot_result 1 "? Cannot inspect file block in ~/.ssh/config" "" "$mode" ssh
    [[ "$output" != *PRIVATE_FIXTURE* && "$(cat "$HOME/.ssh/config")" == 'Host manual' ]]
  done
}
