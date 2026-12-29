# A shim can still be on PATH after the underlying CLI was removed.
op_cli_installed() (
  set -f
  IFS=:
  for dir in $PATH; do
    case ${dir%/} in ''|"$HOME/.local/share/dotfiles/shims") continue ;; esac
    if [ -f "$dir/$1" ] && [ -x "$dir/$1" ]; then return 0; fi
  done
  return 1
)

# Only 1Password can initialize a plugin. Inspect the files without loading
# them or requesting access to a vault, even during apply.
op_plugin_setup() {
  for cli in op "$1"; do
    op_cli_installed "$cli" || { fail "op plugin $1: $cli is missing. Run dot apply packages"; return; }
  done

  # A failed directory lookup can also make a file appear absent.
  for dir in "$HOME/.config" "$HOME/.config/op" "$HOME/.config/op/plugins"; do
    if [ -e "$dir" ] || [ -L "$dir" ]; then
      if [ ! -d "$dir" ] || [ ! -x "$dir" ]; then
        fail "op plugin $1: cannot access $dir"
        return
      fi
    fi
  done
  missing_plugin=0
  for file in "$HOME/.config/op/plugins/$1.json" "$HOME/.config/op/plugins.sh"; do
    if [ ! -e "$file" ] && [ ! -L "$file" ]; then
      missing_plugin=1
    elif [ ! -f "$file" ] || [ ! -r "$file" ] || [ ! -s "$file" ]; then
      fail "op plugin $1: cannot read a nonempty setup file at $file"
      return
    fi
  done
  if [ "$missing_plugin" = 1 ]; then
    changed "1Password plugin for $1" "missing setup files" "run op plugin init $1 in your terminal"
  else
    note "setup files present, login not checked"
    op_retire_shim "$1"
  fi
}

# Files backed up to 1Password as Document items, via op(1). Used by
# dot conf; dot check reports the backup's state.

# Where the last upload of each file is recorded (per Mac, outside the repo).
DOT_STATE=${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles

# op_record <title>: the file that records the last upload of <title>.
op_record() {
  printf '%s/%s.sha256' "$DOT_STATE" "$(printf %s "$1" | tr -cs 'A-Za-z0-9\n' - | sed 's/-*$//')"
}

# Always hash stdin. Check the command separately from its output so a
# partial result or a failed pipeline cannot become a backup record.
op_checksum() {
  digest=$(shasum -a 256 2>/dev/null < "$1") || return 1
  backup_hash=${digest%% *}
  case $backup_hash in *[!a-f0-9]*) return 1 ;; esac
  [ "${#backup_hash}" = 64 ] && [ "$digest" = "$backup_hash  -" ]
}

# Inspect only local state. Keep the checksum for a successful upload so
# a later edit of dot.toml cannot accidentally be recorded as backed up.
op_backup_state() {
  backup_record=$(op_record "$1") || return 1
  op_checksum "$2" || return 1
  if file_absent "$backup_record"; then
    backup_state=never
    return 0
  fi
  [ -f "$backup_record" ] && [ ! -L "$backup_record" ] || return 1
  previous=$(cat "$backup_record" 2>/dev/null) || return 1
  case $previous in *[!a-f0-9]*) return 1 ;; esac
  [ "${#previous}" = 64 ] || return 1
  if [ "$previous" = "$backup_hash" ]; then backup_state=same; else backup_state=changed; fi
}

op_backup_unverified() {
  unverified "dot.toml backup" "Could not verify the local backup record or checksum. Check access to dot.toml and the state directory." "backup"
}

# Only a complete list can establish absence. Never fetch document contents.
# Reject malformed responses and duplicate or untagged matches, even with force.
op_document_target() (
  [ -z "${OP_SERVICE_ACCOUNT_TOKEN:-}${OP_CONNECT_HOST:-}${OP_CONNECT_TOKEN:-}" ] || exit 1
  documents=$(op document list --format json 2>/dev/null) || exit 1
  printf '%s\n' "$documents" | /usr/bin/jq -esr --arg title "$1" '
    select(length == 1) | .[0] | select(type == "array")
    | select(all(.[]; (.title | type == "string" and length > 0)
                      and (.id | type == "string" and length > 0)))
    | map(select(.title == $title))
    | if length == 0 then "absent"
      elif length == 1 then .[0]
        | select(.tags | type == "array" and index("dotfiles") != null)
        | .id | select(type == "string" and test("^[a-zA-Z0-9]+$"))
        | "id:" + .
      else empty end
  ' 2>/dev/null
)

op_save_record() (
  mkdir -p "$DOT_STATE" || exit 1
  temp=$(mktemp "$DOT_STATE/backup.XXXXXXXX") || exit 1
  trap 'rm -f "$temp"' EXIT
  printf '%s\n' "$backup_hash" > "$temp" && mv -f "$temp" "$backup_record"
)

# Explicit dot conf backup only. Use the checked ID rather than resolving a
# title a second time. --force only authorizes the first overwrite.
op_document() {
  op_backup_state "$1" "$2" || { op_backup_unverified; return; }
  [ "$backup_state" != same ] || return 0
  [ "$DOT_MODE" = apply ] || return 0

  if ! target=$(op_document_target "$1"); then
    unverified "dot.toml backup" "Could not verify the backup. Check 1Password access and look for duplicate or untagged documents." "backup"
    return
  fi
  case $target in
    absent)
      op document create "$2" --title "$1" --tags dotfiles >/dev/null 2>&1 ||
        { fail "1Password document creation failed"; return; } ;;
    id:*)
      if [ "$backup_state" = never ] && [ "${DOT_FORCE:-0}" != 1 ]; then
        fail "1Password already has this backup. Restore it first (dot conf restore), or replace it with --force."
        return
      fi
      op document edit "${target#id:}" "$2" >/dev/null 2>&1 ||
        { fail "1Password document update failed"; return; } ;;
    *) op_backup_unverified; return ;;
  esac
  op_save_record || { fail "Backup uploaded but the local record could not be saved. Check the state directory."; return; }
  DOT_CHANGED=1
  if [ "$backup_state" = changed ]; then from="changed since the last backup"; else from="not backed up from this Mac"; fi
  changed "1Password \"$1\"" "$from" "backed up"
}

# Project secrets, for dot secret: API Credential items tagged "dotfiles" in
# the vault set under [secrets] in dot.toml. A value only ever travels
# through pipes, never as an argument (visible in the process list) or a file.

# op_secret_ref <vault> <name>: the reference a .env.schema uses.
op_secret_ref() { printf 'op://%s/%s/credential' "$1" "$2"; }

# op_secret_exists <vault> <name>: true if the item exists. Fails on any
# other error (not signed in, no such vault).
op_secret_exists() {
  err=$(op item get "$2" --vault "$1" --format json 2>&1 >/dev/null) && return 0
  case $err in *"isn't an item"*|*"not found"*) return 1 ;; esac
  printf '%s\n' "$err" | sed 's/^\[ERROR\] [0-9/]* [0-9:]* //' >&2
  exit 1
}

# op_secret_add <vault> <name>: creates the item with the value on stdin.
op_secret_add() {
  /usr/bin/jq -Rs --arg title "$2" '{title: $title, category: "API_CREDENTIAL", tags: ["dotfiles"],
    fields: [{id: "credential", type: "CONCEALED", label: "credential", value: .}]}' |
    op item create --vault "$1" --format json - >/dev/null
}

# op_secret_update <vault> <name>: replaces the item's value with stdin,
# keeping everything else in the item.
op_secret_update() {
  # Read first: in a pipe, a failed read would reach the edit as empty input.
  # printf is a builtin, so the item never becomes a command's argument.
  item=$(op item get "$2" --vault "$1" --format json) || return
  { /usr/bin/jq -Rs '{value: .}'; printf '%s' "$item"; } |
    /usr/bin/jq -s '.[0].value as $v | .[1] | (.fields[] | select(.id == "credential") | .value) = $v' |
    op item edit "$2" --vault "$1" --format json >/dev/null
}

# op_secret_list <vault>: one line per secret, tab-separated: name, updated.
# Fails when op does: an error must not read as an empty list.
op_secret_list() {
  list=$(op item list --vault "$1" --tags dotfiles --categories "API Credential" --format json) || return
  printf '%s' "$list" | /usr/bin/jq -r 'sort_by(.title)[] | [.title, .updated_at[:10]] | @tsv'
}

# Remove only the exact link created by link(). The source may already be gone.
op_retire_shim() {
  dir=$HOME/.local/share/dotfiles/shims
  target=$dir/$1
  if [ -L "$dir" ] || { [ -d "$dir" ] && [ ! -x "$dir" ]; }; then
    fail "cannot safely inspect $dir"
    return
  fi
  [ -e "$target" ] || [ -L "$target" ] || return 0
  if [ ! -L "$target" ] || [ "$(readlink "$target")" != "$DOT_LIVE/src/shims/op-plugin" ]; then
    fail "unmanaged $target: inspect it before switching"
    return
  fi
  if [ "$1" = vercel ] && [ -f "$HOME/Library/Application Support/com.vercel.cli/auth.json" ]; then
    fail "check the saved Vercel login before removing the legacy shim (see the Vercel guide)"
    return
  fi
  if [ "$DOT_MODE" = apply ]; then
    rm "$target" || { fail "cannot remove $target"; return; }
    DOT_CHANGED=1
    effect "Open a new terminal to use the 1Password Shell Plugin."
  fi
  changed "legacy $1 shim" "installed" "removed"
}
