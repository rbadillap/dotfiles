load ../helpers/setup

plugin_files() {
  mkdir -p "$HOME/.config/op/plugins"
  echo '{}' > "$HOME/.config/op/plugins/gh.json"
  echo '{}' > "$HOME/.config/op/plugins/vercel.json"
  cat > "$HOME/.config/op/plugins.sh" <<'SCRIPT'
echo sourced >> "$HOME/unexpected"
SCRIPT
}

@test "op plugin guides manual setup on a clean Mac without running a CLI" {
  for cli in gh vercel; do
    dot_result 1 "op plugin init $cli" "" check op plugin "$cli"
    dot_result 0 "op plugin init $cli" "" apply op plugin "$cli"
  done
  [ ! -e "$HOME/.config/op" ]
  mkdir -p "$HOME/.config/op"
  : > "$HOME/.config/op/plugins"
  dot_result 1 "cannot access" "" check op plugin gh
  [ ! -s "$HOME/calls" ]
}

@test "op plugin checks only local files and leaves existing setup alone" {
  plugin_files
  for mode in check apply apply; do
    dot_result 0 "login not checked" "" "$mode" op plugin gh
    dot_result 0 "login not checked" "" "$mode" op plugin vercel
  done
  rm "$HOME/.config/op/plugins/vercel.json"
  dot_result 0 "✓ op plugin gh" "" check op plugin gh
  dot_result 1 "op plugin init vercel" "" check op plugin vercel
  rm "$HOME/.config/op/plugins.sh"
  dot_result 1 "op plugin init gh" "" check op plugin gh
  mkdir "$HOME/.config/op/plugins.sh"
  dot_result 1 "cannot read" "" apply op plugin gh
  [ ! -s "$HOME/calls" ]
}

@test "op plugin rejects invalid input and distinguishes a shim from an installed CLI" {
  dot_result 1 "expected" "" check op plugin invalid
  dot_result 1 "expected" "" check op plugin gh vercel
  plugin_files
  local shims="$HOME/.local/share/dotfiles/shims"
  mkdir -p "$shims"
  rm "$HOME/guards/gh"
  ln -s "$HOME/system" "$shims/gh"
  run isolated /usr/bin/env PATH="$shims:$HOME/bin:$HOME/guards" "$REPO/bin/dot" check op plugin gh
  [ "$status" -eq 1 ]
  [[ "$output" == *"gh is missing"* ]]
  rm "$HOME/guards/op"
  dot_result 1 "op is missing" "" check op plugin vercel
  [ ! -s "$HOME/calls" ]
}

@test "isolated Zsh loads official plugin functions once and reaches the underlying CLIs" {
  plugin_files
  cat > "$HOME/.config/op/plugins.sh" <<'SCRIPT'
echo loaded >> "$HOME/calls"
gh() { command gh "$@"; }
vercel() { command vercel "$@"; }
SCRIPT
  for cli in gh vercel; do
    cat > "$HOME/bin/$cli" <<'SCRIPT'
#!/bin/sh
echo "${0##*/} $*" >> "$HOME/calls"
SCRIPT
    chmod +x "$HOME/bin/$cli"
  done
  # shellcheck disable=SC2016
  run isolated /bin/zsh -dfi +m -c '
    source "$1" && source "$1" || exit 1
    (( $+functions[gh] && $+functions[vercel] )) || exit 2
    gh repo view && vercel whoami
  ' zsh "$REPO/config/shell/isolated/op.zsh"
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/calls")" = "loaded
gh repo view
vercel whoami" ]
}

@test "isolated Zsh refuses a legacy shim and requires both plugins" {
  plugin_files
  local shims="$HOME/.local/share/dotfiles/shims"
  mkdir -p "$shims"
  ln -s "$HOME/system" "$shims/gh"
  # shellcheck disable=SC2016
  run isolated /bin/zsh -dfi +m -c '
    path=("$HOME/.local/share/dotfiles/shims" $path)
    [[ $(whence -p gh) = "$HOME/.local/share/dotfiles/shims/gh" ]] || exit 2
    source "$1/isolated/op.zsh"
  ' zsh "$REPO/config/shell"
  [ "$status" -eq 1 ]
  [[ "$output" == *"shims"* ]]
  # shellcheck disable=SC2016
  local load_plugin='source "$1"'
  run isolated /bin/zsh -df -c "$load_plugin" zsh "$REPO/config/shell/isolated/op.zsh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"interactive"* ]]
  rm "$HOME/.config/op/plugins.sh"
  run isolated /bin/zsh -dfi +m -c "$load_plugin" zsh "$REPO/config/shell/isolated/op.zsh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"plugins.sh"* ]]
  echo 'gh() { return 1; }' > "$HOME/.config/op/plugins.sh"
  run isolated /bin/zsh -dfi +m -c "$load_plugin" zsh "$REPO/config/shell/isolated/op.zsh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"both gh and vercel"* ]]
  [ ! -s "$HOME/calls" ]
}

@test "Vercel migration removes only the managed link once and leaves gh untouched" {
  plugin_files
  local shims="$HOME/.local/share/dotfiles/shims" target="$HOME/.local/share/dotfiles/live/src/shims/op-plugin"
  mkdir -p "$shims"
  ln -s "$target" "$shims/vercel"
  ln -s "$target" "$shims/gh"
  dot_result 1 "legacy" "" check op plugin vercel
  [ -L "$shims/vercel" ]
  dot_result 0 "legacy" "" apply op plugin vercel
  [ ! -L "$shims/vercel" ]
  dot_result 0 "✓ op plugin vercel" "" apply op plugin vercel
  [ "$(readlink "$shims/gh")" = "$target" ]
  ln -s "$HOME/custom" "$shims/vercel"
  dot_result 1 "unmanaged" "" apply op plugin vercel
  [ "$(readlink "$shims/vercel")" = "$HOME/custom" ]
  rm "$shims/vercel"
  echo user > "$shims/vercel"
  dot_result 1 "unmanaged" "" apply op plugin vercel
  [ "$(cat "$shims/vercel")" = user ]
  [ ! -s "$HOME/calls" ]
}

@test "scripts and agent shells never source personal plugins" {
  plugin_files
  local marker
  for marker in CODEX_SANDBOX CLAUDECODE CURSOR_AGENT AI_AGENT; do
    run isolated /usr/bin/env "$marker=1" /bin/zsh -dfi +m "$REPO/config/shell/op.zsh"
    [ "$status" -eq 0 ]
  done
  run isolated /bin/zsh -df "$REPO/config/shell/op.zsh"
  [ "$status" -eq 0 ]
  guard
}

@test "missing plugin files and a saved login keep the legacy Vercel link" {
  local shims="$HOME/.local/share/dotfiles/shims"
  mkdir -p "$shims" "$HOME/Library/Application Support/com.vercel.cli"
  ln -s "$HOME/.local/share/dotfiles/live/src/shims/op-plugin" "$shims/vercel"
  dot_result 0 "op plugin init vercel" "" apply op plugin vercel
  [ -L "$shims/vercel" ]
  plugin_files
  echo '{}' > "$HOME/Library/Application Support/com.vercel.cli/auth.json"
  dot_result 1 "saved Vercel login" "" apply op plugin vercel
  [ -L "$shims/vercel" ]
  [ ! -s "$HOME/calls" ]
}

@test "a user definition survives startup and removing the plugin restores native resolution" {
  plugin_files
  # shellcheck disable=SC2016
  run isolated /bin/zsh -dfi +m -c '
    vercel() { return 74; }
    source "$1"
    vercel
  ' zsh "$REPO/config/shell/op.zsh"
  [ "$status" -eq 74 ]
  rm "$HOME/.config/op/plugins.sh"
  # shellcheck disable=SC2016
  run isolated /bin/zsh -dfi +m -c '
    source "$1"
    [[ $(whence -w vercel) == "vercel: command" ]]
  ' zsh "$REPO/config/shell/op.zsh"
  [ "$status" -eq 0 ]
  guard
}

@test "GitHub migration leaves agent data in place and removes only the managed link" {
  plugin_files
  local base="$HOME/.local/share/dotfiles"
  mkdir -p "$base/shims" "$base/agent-tokens"
  echo fixture > "$base/agent-tokens/gh"
  ln -s "$base/live/src/shims/op-plugin" "$base/shims/gh"
  dot_result 1 "legacy" "" check op plugin gh
  [ -L "$base/shims/gh" ]
  dot_result 0 "legacy" "" apply op plugin gh
  [ ! -L "$base/shims/gh" ]
  dot_result 0 "✓ op plugin gh" "" apply op plugin gh
  [ "$(cat "$base/agent-tokens/gh")" = fixture ]
  ln -s "$HOME/custom" "$base/shims/gh"
  dot_result 1 "unmanaged" "" apply op plugin gh
  [ "$(readlink "$base/shims/gh")" = "$HOME/custom" ]
  dot_result 1 "unknown setting" "" check op shim gh
  dot_result 1 "unknown setting" "" check op agent-token gh example
  [ ! -s "$HOME/calls" ]
}

@test "GitHub and Vercel use the same interactive plugin file without adding a shim directory" {
  plugin_files
  mkdir -p "$HOME/.local/share/dotfiles/shims"
  cat > "$HOME/.config/op/plugins.sh" <<'SCRIPT'
echo loaded >> "$HOME/calls"
gh() { return 72; }
vercel() { return 73; }
SCRIPT
  # shellcheck disable=SC2016
  run isolated /bin/zsh -dfi +m -c '
    source "$1" && source "$1" || exit 1
    [[ $PATH != *dotfiles/shims* ]] || exit 2
    (( $+functions[gh] && $+functions[vercel] )) || exit 3
    gh repo view
    [[ $? == 72 ]] || exit 4
    vercel whoami
  ' zsh "$REPO/config/shell/op.zsh"
  [ "$status" -eq 73 ]
  [ "$(cat "$HOME/calls")" = loaded ]
}
