# On a new Mac the optional HostName may be unset. Only accept that
# result if the corresponding SystemConfiguration dictionary confirms it.
scutil_name() {
  desired=$1
  shift
  for name in ComputerName HostName LocalHostName; do
    if have=$(scutil --get "$name" 2>/dev/null); then
      [ "$have" != "$desired" ] || continue
    elif [ "$?" = 1 ] && [ "$name" = HostName ] &&
      names=$(plutil -extract System.System xml1 -o - /Library/Preferences/SystemConfiguration/preferences.plist 2>/dev/null) &&
      plist_lacks_key HostName "$names"; then
      have='(unset)'
    else
      unverified "system hostname" "Could not verify $name. Check scutil --get $name in your terminal." "computer name changes"
      return
    fi
    set -- "$@" "$name" "$have"
  done
  while [ "$#" -gt 0 ]; do
    if [ "$DOT_MODE" = apply ]; then
      sudo scutil --set "$1" "$desired" || { fail "Could not set $1"; return; }
      DOT_CHANGED=1
    fi
    changed "$1" "$2" "$desired" sudo
    shift 2
  done
}
