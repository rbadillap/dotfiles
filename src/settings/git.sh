# Git settings. Identity comes from dot.toml; see config/git.conf.

# git name <name>   author name on commits; may contain spaces
git_name() {
  [ -n "$*" ] || { fail "git name: empty"; return; }
  gitconfig user.name "$*"
}

# git email <email>
git_email() {
  case $1 in
    ?*@?*.?*) gitconfig user.email "$1" ;;
    *) fail "git email: not an email address: '$1'" ;;
  esac
}

# git signing-key <title>   sign every commit and tag with this 1Password SSH
# key (by item title). Signing asks for Touch ID. Also lets git verify
# signatures locally (git log --show-signature).
git_signing_key() {
  key=$(ssh_pubkey "$*") || { unverified "git signing-key" "Check access to the SSH agent." "Git signing changes"; return; }
  [ -n "$key" ] || { fail "git signing-key: check the SSH key title and agent access"; return; }
  git_read --global user.email || return 0
  # shellcheck disable=SC2154 # git_read sets git_value.
  email=$git_value
  [ -n "$email" ] || { fail "git signing-key: set 'git email' first"; return; }
  git_signers_readable || return 0
  # shellcheck disable=SC2154 # git_signers_readable sets signers.
  git_configure --global gpg.format ssh \
    --global gpg.ssh.program /Applications/1Password.app/Contents/MacOS/op-ssh-sign \
    --global user.signingkey "$key" \
    --global commit.gpgsign true \
    --global tag.gpgsign true \
    --global gpg.ssh.allowedSignersFile "$signers" || return 0
  file_block "$signers" 644 "$email $key"
}

# git identity <dir> <name> <email>   commits in repos under <dir> use this
# name and email instead of the global ones (git's includeIf). <dir> may start
# with ~. Signing keeps the global key; the email is added to allowed_signers
# so git can verify those commits locally.
git_identity() {
  [ $# -eq 3 ] || { fail "git identity: expected <dir> <name> <email>"; return; }
  case $1 in "~"/*) dir=$HOME/${1#"~/"} ;; /*) dir=$1 ;; *) fail "git identity: <dir> must be absolute or start with ~/"; return ;; esac
  case $3 in ?*@?*.?*) ;; *) fail "git identity: not an email address: '$3'"; return ;; esac
  dir=${dir%/}/
  file=$HOME/.config/git/identities/$(printf %s "${dir#"$HOME"/}" | tr -c 'A-Za-z0-9\n' - | sed 's/-*$//')
  # Different folders can map to the same file name (company-a, company_a):
  # refuse rather than let one identity overwrite the other's file.
  includes=$(git_config_keys --global) || { git_unverified "conditional includes"; return; }
  while IFS= read -r include; do
    case $include in
      "includeif.gitdir:$dir.path") continue ;;
      includeif.gitdir:*.path|includeif.gitdir/i:*.path) ;;
      *) continue ;;
    esac
    git_read --global "$include" || return 0
    # shellcheck disable=SC2154 # git_read sets git_present.
    [ "$git_present" = 1 ] || { git_unverified "conditional includes"; return; }
    [ "$git_value" != "$file" ] || { fail "git identity: two folders would share one identity file. Rename one folder."; return; }
  done <<EOF
$includes
EOF
  git_read --global user.signingkey || return 0
  key=$git_value
  if [ -n "$key" ]; then git_signers_readable || return 0; fi
  git_configure "--file=$file" user.name "$2" "--file=$file" user.email "$3" \
    --global "includeIf.gitdir:$dir.path" "$file" || return 0
  [ -n "$key" ] || return 0
  file_block "$signers" 644 "$3 $key"
}

# git identities <table>   one `git identity` per table under <table> in
# dot.toml, each with dir, name and email: $git.identity.* reads
# [git.identity.<label>] tables. None is fine.
git_identities() {
  [ $# -eq 1 ] || { fail "git identities: expected a table, such as \$git.identity.*"; return; }
  [ -n "$(conf_tables "$1")" ] || { note "no [$1.*] tables in dot.toml"; return 0; }
  for id in $(conf_tables "$1"); do
    dir=$(conf_get "$1.$id.dir") && name=$(conf_get "$1.$id.name") && email=$(conf_get "$1.$id.email") ||
      { fail "git identities: [$1.$id] needs dir, name and email"; continue; }
    git_identity "$dir" "$name" "$email"
  done
}
