# Git can return 1 for a missing key even when a file cannot be read.
# Check the key list independently. A fresh home can lack the file itself.
git_config_keys() (
  case $1 in
    --global)
      if [ -n "${GIT_CONFIG_GLOBAL:-}" ]; then
        file_absent "$GIT_CONFIG_GLOBAL" && exit 0
      elif file_absent "$HOME/.gitconfig" &&
        file_absent "${XDG_CONFIG_HOME:-$HOME/.config}/git/config"; then
        exit 0
      fi ;;
    --file=*) file_absent "${1#--file=}" && exit 0 ;;
  esac
  git config "$1" --name-only --list 2>/dev/null
)

git_unverified() {
  case $1 in include*|Include*) set -- "conditional includes" ;; esac
  unverified "git" "Could not verify $1. Check Git configuration syntax and file access." "dependent Git changes"
}

# Preserve present but empty values. A scalar setting must have one value.
git_read() {
  if git_value=$(git config "$1" --get-all "$2" 2>/dev/null); then
    case $git_value in *'
'*) git_unverified "$2"; return 1 ;; esac
    git_present=1
  elif [ "$?" = 1 ] && keys=$(git_config_keys "$1") &&
    printf '%s\n' "$keys" | awk -v key="$2" 'tolower($0) == tolower(key) { found=1 } END { exit found }'; then
    git_present=0
    git_value=
  else
    git_unverified "$2"
    return 1
  fi
}

# Scope, key and target value for each part of one setting. Read all
# prerequisites before creating a directory or changing the first key.
git_configure() {
  count=$#
  while [ "$count" -gt 0 ]; do
    git_read "$1" "$2" || return 1
    if [ "$git_present" = 0 ]; then
      set -- "$@" "$1" "$2" "$3" '(unset)'
    elif [ "$git_value" != "$3" ]; then
      set -- "$@" "$1" "$2" "$3" '(different)'
    fi
    shift 3
    count=$((count - 3))
  done
  while [ "$#" -gt 0 ]; do
    if [ "$DOT_MODE" = apply ]; then
      if [ "$1" != --global ]; then
        mkdir -p "$(dirname "${1#--file=}")" || { fail "Cannot create the Git identity directory"; return 1; }
      fi
      git config "$1" "$2" "$3" 2>/dev/null || { fail "Cannot write Git setting $2"; return 1; }
      DOT_CHANGED=1
    fi
    changed "git $2" "$4" "configured"
    shift 4
  done
}

gitconfig() {
  if [ "$1" = -f ]; then
    git_configure "--file=$2" "$3" "$4" || return 0
  else
    git_configure --global "$1" "$2" || return 0
  fi
}

git_signers_readable() {
  signers=$HOME/.config/git/allowed_signers
  if file_absent "$signers" || { [ -f "$signers" ] && cat "$signers" >/dev/null 2>&1; }; then
    return 0
  fi
  git_unverified allowed_signers
  return 1
}
