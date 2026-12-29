# Observe only the current user's Hammerspoon process. pgrep can return
# 1 with a diagnostic when it cannot list processes. Only silence means
# there was no match.
HS_LINKED=0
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
  # A queued restart already opens a closed app at the end of apply.
  grep -qxF Hammerspoon "$DOT_RESTARTS" && return 0

  hs_process
  case $HS_PROCESS in
    running) return 0 ;;
    stopped) open -g -a Hammerspoon || fail "Could not open Hammerspoon. Check that it is installed and try opening it manually." ;;
    unknown) hs_unverified ;;
  esac
}
