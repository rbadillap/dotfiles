# Source manually in a fresh interactive zsh -f. dot init loads only the
# top-level *.zsh files, so the regular shell keeps its shims.
if [[ ! -o interactive || -o rcs ]]; then
  print -u2 'Start a fresh interactive zsh -f first.'
  return 1
fi
for _dot_dir in "${path[@]}"; do
  if [[ $_dot_dir -ef $HOME/.local/share/dotfiles/shims ]]; then
    unset _dot_dir
    print -u2 'Start with a clean PATH without the dot shims.'
    return 1
  fi
done
unset _dot_dir

if [[ ! -f ~/.config/op/plugins.sh || ! -r ~/.config/op/plugins.sh ]]; then
  print -u2 'Cannot read ~/.config/op/plugins.sh. Check the 1Password plugin setup.'
  return 1
fi
if (( ! ${+_dot_plugins_loaded} )); then
  source ~/.config/op/plugins.sh || return 1
  typeset -g _dot_plugins_loaded=1
fi
if ! (( (${+functions[gh]} || ${+aliases[gh]}) && (${+functions[vercel]} || ${+aliases[vercel]}) )); then
  print -u2 'Expected both gh and vercel in plugins.sh. Exit and check the plugin setup.'
  return 1
fi
