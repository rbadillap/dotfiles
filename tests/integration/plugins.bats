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
