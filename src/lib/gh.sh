# GitHub account settings via gh(1). Sourced by dot.

# These two setup writes need a person at the terminal. Never invoke a
# personal plugin from unattended apply or retry denied access another way.
gh_setup_terminal() {
  if { [ -t 0 ] || [ -t 2 ]; } &&
     [ -z "${AI_AGENT:-}${CLAUDECODE:-}${CODEX_SANDBOX:-}${CODEX_THREAD_ID:-}${CURSOR_AGENT:-}${GEMINI_CLI:-}" ]; then
    return 0
  fi
  fail "GitHub setup requires your terminal. Run dot apply $1 there."
  return 1
}

# gh_ssh_key <user> <authentication|signing> <public key> <title>
# check reads GitHub's public key lists, so it needs no token and no Touch ID;
# only apply goes through gh (and 1Password).
gh_ssh_key() {
  user=$1; shift
  case $1 in
    signing) url=https://api.github.com/users/$user/ssh_signing_keys ;;
    *)       url=https://github.com/$user.keys ;;
  esac
  if ! list=$(curl -fsS "$url" 2>&1); then
    fail "GitHub $1 keys: can't read $url ($list)"
    return
  fi
  material=$(printf %s "$2" | awk '{ print $2 }')
  case $list in *"$material"*) return 0 ;; esac

  if [ "$DOT_MODE" = apply ]; then
    gh_setup_terminal github || return 1
    keyfile=$(mktemp) || { fail "cannot create public key file"; return 1; }
    if ! printf '%s\n' "$2" > "$keyfile"; then
      rm -f "$keyfile"
      fail "cannot write public key file"
      return 1
    fi
    if ! op plugin run -- gh ssh-key add "$keyfile" --type "$1" --title "$3" >/dev/null 2>&1; then
      rm -f "$keyfile"
      fail "gh ssh-key add failed"
      return 1
    fi
    rm -f "$keyfile"
    DOT_CHANGED=1
  fi
  changed "GitHub $1 key" "missing" "$3"
}

# gh_ext <owner/gh-name>: a gh extension is installed, or installed on apply.
# check reads gh's extensions folder, so it needs no token and no Touch ID
# (gh extension list itself wants a login). Install only; upgrades are
# gh extension upgrade's.
gh_ext() {
  dir=${XDG_DATA_HOME:-$HOME/.local/share}/gh/extensions/${1#*/}
  [ -d "$dir" ] && return 0
  if [ "$DOT_MODE" = apply ]; then
    gh_setup_terminal "gh extension $1" || return 0
    if ! op plugin run -- gh extension install "$1" >/dev/null 2>&1; then
      fail "gh extension install $1 failed. Check the GitHub plugin in your terminal."
      return
    fi
    DOT_CHANGED=1
  fi
  changed "gh extension $1" "not installed" "installed"
}
