# Varlock's own settings, via the varlock command. Used by dot check and apply.

# Only a missing file or key implies the default. Require one JSON object
# and an actual boolean when the key is present.
varlock_telemetry_read() {
  if file_absent "$1"; then
    echo enable
    return
  fi
  [ -f "$1" ] || return 1
  /usr/bin/jq -ers '
    if length != 1 or (.[0] | type) != "object" then empty
    elif (.[0] | has("telemetryDisabled") | not) then "enable"
    elif .[0].telemetryDisabled == true then "disable"
    elif .[0].telemetryDisabled == false then "enable"
    else empty end
  ' "$1" 2>/dev/null
}

# varlock_telemetry_state <enable|disable>: Varlock's anonymous usage analytics.
varlock_telemetry_state() {
  command -v varlock >/dev/null 2>&1 || { fail "Varlock isn't installed (dot apply packages)"; return; }
  have=$(varlock_telemetry_read "$HOME/.config/varlock/config.json") || {
    unverified "varlock telemetry" "Check read access and JSON in ~/.config/varlock/config.json." "telemetry change"
    return
  }
  [ "$have" = "$1" ] && return 0
  if [ "$DOT_MODE" = apply ]; then
    varlock telemetry "$1" >/dev/null 2>&1 || { fail "varlock telemetry $1 failed"; return; }
    DOT_CHANGED=1
  fi
  changed "Varlock telemetry" "${have}d" "${1}d"
}
