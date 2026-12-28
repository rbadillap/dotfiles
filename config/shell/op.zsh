# GitHub still uses its shim for scripts and agents.
if [[ -d ~/.local/share/dotfiles/shims && $path[1] != ~/.local/share/dotfiles/shims ]]; then
  path=(~/.local/share/dotfiles/shims $path)
fi

# Personal plugin functions belong only in an interactive human shell.
[[ -o interactive ]] || return 0
[[ -z ${AI_AGENT:-}${CLAUDECODE:-}${CODEX_SANDBOX:-}${CODEX_THREAD_ID:-}${CURSOR_AGENT:-}${GEMINI_CLI:-} ]] || return 0
[[ -r ~/.config/op/plugins.sh && -f ~/.config/op/plugins/vercel.json ]] || return 0
if [[ -e ~/.local/share/dotfiles/shims/vercel || -L ~/.local/share/dotfiles/shims/vercel ]]; then
  print -u2 'Check the old Vercel shim with dot check op plugin vercel.'
  return 0
fi

# 1Password generates one file for all plugins. Leave existing definitions
# alone and discard its gh definition while the GitHub shim is installed.
(( ${+functions[vercel]} || ${+aliases[vercel]} || ${+functions[gh]} || ${+aliases[gh]} )) && return 0
source ~/.config/op/plugins.sh || print -u2 'Could not load 1Password Shell Plugins.'
(( ${+functions[gh]} )) && unfunction gh
(( ${+aliases[gh]} )) && unalias gh
if ! (( ${+functions[vercel]} || ${+aliases[vercel]} )); then
  print -u2 'Run op plugin init vercel in your terminal.'
fi
