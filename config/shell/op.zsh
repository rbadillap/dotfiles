# Personal plugin functions belong only in an interactive human shell.
[[ -o interactive ]] || return 0
[[ -z ${AI_AGENT:-}${CLAUDECODE:-}${CODEX_SANDBOX:-}${CODEX_THREAD_ID:-}${CURSOR_AGENT:-}${GEMINI_CLI:-} ]] || return 0
[[ -f ~/.config/op/plugins.sh && -r ~/.config/op/plugins.sh ]] || return 0

# 1Password generates one file for all plugins. Leave existing definitions alone.
(( ${+functions[vercel]} || ${+aliases[vercel]} || ${+functions[gh]} || ${+aliases[gh]} )) && return 0
source ~/.config/op/plugins.sh || print -u2 'Could not load 1Password Shell Plugins.'
