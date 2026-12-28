# Only an apply that includes the linked config should open a stopped
# Hammerspoon when its files already match.
HS_LINKED=0

hs_start() {
  [ "$DOT_MODE" = apply ] && [ "$HS_LINKED" = 1 ] || return 0
  [ ! -s "$DOT_DRIFT" ] || return 0
  # A queued restart already opens a closed app at the end of apply.
  grep -qxF Hammerspoon "$DOT_RESTARTS" && return 0

  # pgrep can also exit 1 with a diagnostic when it can't list processes.
  if ! uid=$(id -u); then fail "Cannot check Hammerspoon for this user"; return; fi
  if result=$(pgrep -x -u "$uid" Hammerspoon 2>&1); then
    return 0
  elif [ "$?" != 1 ] || [ -n "$result" ]; then
    fail "Cannot check Hammerspoon in this session"
    return
  fi
  open -g -a Hammerspoon || fail "Could not open Hammerspoon. Check that it is installed and try opening it manually."
}
