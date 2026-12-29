# Observe only the current user's Hammerspoon process. pgrep can return
# 1 with a diagnostic when it cannot list processes. Only silence means
# there was no match.
HS_LINKED=0
HS_LINK_CHANGED=0
HS_TILES=0

hs_process() {
  HS_PROCESS=unknown
  uid=$(id -u 2>/dev/null) || return 0
  case $uid in ''|*[!0-9]*) return 0 ;; esac
  if result=$(pgrep -x -u "$uid" Hammerspoon 2>&1); then
    case $result in
      ''|*[!0-9[:space:]]*) return 0 ;;
      *[0-9]*) HS_PROCESS=running ;;
    esac
  elif [ "$?" = 1 ] && [ -z "$result" ]; then
    HS_PROCESS=stopped
  fi
}

hs_unverified() {
  unverified "Cannot check Hammerspoon in this session" "Look for Hammerspoon under your user in Activity Monitor." "launch"
}

hs_check() {
  [ "$HS_LINKED" = 1 ] || [ "$HS_TILES" -gt 0 ] || return 0
  hs_process
  begin_setting "Hammerspoon running"
  case $HS_PROCESS in
    stopped) fail "Hammerspoon is not running. Open Hammerspoon or run 'dot apply windows'." ;;
    unknown) hs_unverified ;;
  esac
  noun=shortcuts
  if [ "$HS_TILES" = 1 ]; then noun=shortcut; fi
  note "$HS_TILES $noun configured. Accessibility and active shortcuts unverified."
  if [ "$HS_PROCESS" = running ] && [ "$HS_TILES" -gt 0 ]; then
    note "Try a shortcut on a movable window. If it fails, check Accessibility and the Hammerspoon console."
  fi
  end_setting
}

# Only an apply that includes the linked config should open a stopped
# Hammerspoon when its files already match.
hs_start() {
  [ "$DOT_MODE" = apply ] && [ "$HS_LINKED" = 1 ] || return 0
  [ ! -s "$DOT_DRIFT" ] || return 0
  # Wait for tile validation before queuing a restart for changed links.
  if [ "$HS_LINK_CHANGED" = 1 ]; then
    DOT_CHANGED=1
    restart Hammerspoon
    return
  fi
  # A queued restart already opens a closed app at the end of apply.
  grep -qxF Hammerspoon "$DOT_RESTARTS" && return 0

  hs_process
  case $HS_PROCESS in
    running) return 0 ;;
    stopped) open -g -a Hammerspoon || fail "Could not open Hammerspoon. Check that it is installed and try opening it manually." ;;
    unknown) hs_unverified ;;
  esac
}

# Install a prepared file on the same filesystem. Keep the original until
# every write succeeds and refuse to replace a file edited since inspection.
hs_install_tiles() (
  dir=$(dirname "$tiles") || exit 1
  mkdir -p "$dir" || exit 1
  stage=$(mktemp "$dir/.tiles.XXXXXXXX") || exit 1
  trap 'rm -f "$stage"' EXIT
  if [ "$missing" = 0 ]; then
    [ "$(stat -f %l "$tiles")" = 1 ] || exit 1
    cp -p "$tiles" "$stage" || exit 1
  fi
  cat "$HS_WORK/candidate" > "$stage" || exit 1
  if [ "$missing" = 0 ]; then
    cmp -s "$tiles" "$HS_WORK/input" || exit 1
  else
    chmod 644 "$stage" && file_absent "$tiles" || exit 1
  fi
  mv -f "$stage" "$tiles" || exit 1
)

hs_reconcile() {
  # $1 is the command scope. $2 records a configuration read or parse error.
  tiles=$HOME/.hammerspoon/tiles
  if [ "$1" = partial ] && [ ! -s "$HS_WORK/desired" ]; then return 0; fi
  if [ "$2" = 1 ]; then
    unverified "Cannot determine desired tiles" "Check the declarations and run dot check." "tiles"
    return
  fi
  missing=0 newline=1
  if file_absent "$tiles"; then
    [ -s "$HS_WORK/desired" ] || [ "$HS_LINKED" = 1 ] || return 0
    missing=1
    : > "$HS_WORK/input"
  elif { [ ! -L "$tiles" ] || tiles=$(readlink -f "$tiles"); } &&
       snapshot_text "$tiles" "$HS_WORK/input" &&
       last_byte=$(tail -c 1 "$HS_WORK/input"); then
    if [ -n "$last_byte" ]; then newline=0; fi
  else
    unverified "Cannot read tiles" "Check ~/.hammerspoon/tiles and run dot check." "tiles"
    return
  fi

  complete=1
  if [ "$1" = partial ]; then
    complete=0
  elif [ ! -f "$DOT_ROOT/config/windows.conf" ]; then
    unverified "Missing config/windows.conf" "Restore it and run dot check." "tiles"
    return
  fi
  : > "$HS_WORK/changes"
  if ! LC_ALL=C awk -v complete="$complete" -v newline="$newline" \
       -v changes="$HS_WORK/changes" -v error="$HS_WORK/error" \
       -f "$DOT_ROOT/src/lib/tiles.awk" "$HS_WORK/desired" "$HS_WORK/input" \
       > "$HS_WORK/candidate" 2>/dev/null; then
    reason="Check file access and run dot check."
    if [ -s "$HS_WORK/error" ]; then reason=$(cat "$HS_WORK/error"); fi
    unverified "Cannot reconcile tiles" "$reason" "tiles"
    return
  fi
  if [ "$missing" = 1 ] && [ "$HS_LINKED" = 1 ] && [ ! -s "$HS_WORK/changes" ]; then
    echo "tiles missing empty" >> "$HS_WORK/changes"
  fi
  if [ ! -s "$HS_WORK/changes" ] && [ "$HS_TILES" = 0 ] && [ "$HS_LINKED" = 0 ]; then return 0; fi
  begin_setting "hammerspoon tile"
  if [ -s "$HS_WORK/changes" ]; then
    if [ "$DOT_MODE" = apply ]; then
      if ! hs_install_tiles; then
        fail "Cannot replace tiles. Check permissions, hard links or concurrent edits."
        return
      fi
      # shellcheck disable=SC2034 # restart reads DOT_CHANGED.
      DOT_CHANGED=1
      restart Hammerspoon
    elif [ "$1" = windows ]; then
      note "Run 'dot apply windows' to reconcile these shortcuts."
    fi
    while read -r key old new; do changed "$key" "$old" "$new"; done < "$HS_WORK/changes"
  fi
  end_setting
}
