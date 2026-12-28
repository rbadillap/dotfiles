# The preference belongs to Hammerspoon. Queue one request after all files,
# even when the login setting precedes the tiles. Never infer it from a PID.
HS_LOGIN=keep
HS_RELOAD=none
HS_APP=/Applications/Hammerspoon.app

hs_config_changed() {
  if [ "$DOT_CHANGED" = 1 ]; then
    HS_RELOAD=reload
  elif [ "${1:-}" = linked ] && [ "$HS_RELOAD" = none ]; then
    HS_RELOAD=compare
  fi
}

# Only a clean "no match" means stopped. A different user's app doesn't count.
hs_process() {
  if hs_pid=$(pgrep -x -u "$hs_uid" Hammerspoon 2>&1); then
    case $hs_pid in ''|*[!0-9]*) return 1 ;; esac
  else
    [ "$?" = 1 ] && [ -z "$hs_pid" ] || return 1
  fi
}

hs_available() {
  if [ ! -x "$HS_APP/Contents/MacOS/Hammerspoon" ]; then
    fail "Hammerspoon is missing from /Applications; run 'dot apply apps' first"
    return 1
  fi
  if ! hs_uid=$(id -u) || ! hs_process; then
    fail "Hammerspoon process unknown; check Activity Monitor and retry"
    return 1
  fi
}

hs_login() {
  if [ "$DOT_MODE" = apply ]; then
    HS_LOGIN=$1
    # Delay the result as well. A queued request hasn't succeeded yet.
    # shellcheck disable=SC2034 # Read by end_setting in output.sh.
    DOT_DIRTY=1
    return
  fi
  hs_available || return 0
  if [ -n "$hs_pid" ]; then
    begin_setting "Hammerspoon is running"
  elif [ "$1" = true ]; then
    changed Hammerspoon stopped running
  else
    begin_setting "Hammerspoon is stopped"
  fi
  note "Launch on Login unknown (want $1); check System Settings > General > Login Items & Extensions > Open at Login"
}

# Only apply creates this private, short-lived directory. The Lua module
# acknowledges a specific request by renaming it after reading the API back.
hs_request() (
  dir=$HOME/.hammerspoon/.dot-startup
  mkdir -m 700 "$dir" 2>/dev/null || {
    fail "Hammerspoon: can't create ~/.hammerspoon/.dot-startup; check for another apply or a stale directory"
    return
  }
  cd "$dir" || exit 1
  trap 'rm -f pending request ready same changed failed refused; rmdir "$dir"' EXIT
  trap 'exit 1' HUP INT TERM
  reload=$HS_RELOAD
  if [ -z "$hs_pid" ]; then
    # Include Launch Services in the timeout. A late reply stays in this
    # directory, even if another apply has started.
    (open -g "$HS_APP" || : > refused) </dev/null >/dev/null 2>&1 &
    reload=none
  fi
  printf '%s %s\n' "$HS_LOGIN" "$reload" > pending
  mv pending request
  tries=0
  while [ "$tries" -lt 40 ]; do
    if [ -f refused ]; then
      fail "Hammerspoon launch failed; open it manually and retry"
      return
    fi
    if [ -f failed ]; then
      fail "Hammerspoon couldn't verify Launch on Login; check its Settings and macOS Login Items"
      return
    fi
    if [ -f same ] || [ -f changed ]; then
      if ! hs_process || [ -z "$hs_pid" ]; then
        fail "Hammerspoon didn't stay running; open it and check its Console"
        return
      fi
      if [ "$HS_LOGIN" != keep ]; then
        begin_setting "Hammerspoon reports Launch on Login $HS_LOGIN"
        if [ -f changed ]; then
          previous=true
          if [ "$HS_LOGIN" = true ]; then previous=false; fi
          changed "hs.autoLaunch()" "$previous" "$HS_LOGIN"
        fi
        note "Verify Open at Login in System Settings"
        end_setting
      fi
      return
    fi
    sleep 0.25
    tries=$((tries + 1))
  done
  fail "Hammerspoon timed out; choose Reload Config in its menu, check its Console and retry"
)

hs_finish() {
  [ "$DOT_MODE" = apply ] || return 0
  [ "$HS_LOGIN" != keep ] || [ "$HS_RELOAD" = reload ] || return 0
  hs_available || return 0
  if [ -z "$hs_pid" ]; then
    case $HS_LOGIN in
      keep) return 0 ;;
      false) fail "Hammerspoon is closed; open it and uncheck Launch on Login in its Settings, then retry"; return ;;
    esac
  fi
  if ! launchctl print "gui/$hs_uid" >/dev/null 2>&1; then
    fail "Hammerspoon needs a graphical session; log in to the Mac and retry"
    return
  fi
  for module in init.lua windows.lua startup.lua; do
    if [ ! -f "$HOME/.hammerspoon/$module" ] ||
       [ "$(readlink "$HOME/.hammerspoon/$module")" != "$DOT_LIVE/config/home/.hammerspoon/$module" ]; then
      fail "Hammerspoon needs its live config; run 'dot apply windows' after updating"
      return
    fi
  done
  hs_request
}
