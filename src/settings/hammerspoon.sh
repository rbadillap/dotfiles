# Hammerspoon (desktop automation in Lua): https://www.hammerspoon.org.
# Installed from config/apps.conf; it needs Accessibility permission once
# (manual).

# hammerspoon config <linked>   ~/.hammerspoon/init.lua and each automation
# it loads (windows.lua and startup.lua) are links to this repo's config/home/.hammerspoon/
hammerspoon_config() {
  [ "$1" = linked ] || { fail "hammerspoon config: only 'linked' is supported, got '$1'"; return; }
  for f in windows.lua startup.lua init.lua; do
    link "config/home/.hammerspoon/$f" "$HOME/.hammerspoon/$f"
  done
  hs_config_changed linked
}

# hammerspoon launch-at-login <true|false>   true opens Hammerspoon on apply
# and enables Launch on Login. false disables it while the app is running,
# without opening or quitting it. Omit to leave login alone. Check reports
# process state only; verify startup in System Settings > Login Items.
hammerspoon_launch_at_login() {
  if [ "$#" -ne 1 ] || { [ "$1" != true ] && [ "$1" != false ]; }; then
    fail "hammerspoon launch-at-login: expected true or false"
    return
  fi
  hs_login "$1"
}

# hammerspoon tile <combo> <from>-<to>   the shortcut puts the focused window
# in that range of the screen's width, in percent: 0-30 is the left 30%.
# <combo>: e.g. cmd+opt+left, cmd+shift+opt+up (see src/lib/keys.sh). Kept in
# ~/.hammerspoon/tiles; deleting a line leaves its block there, to remove by
# hand.
hammerspoon_tile() {
  key_combo "$1" || { fail "hammerspoon tile: invalid combo '$1'"; return; }
  case $2 in [0-9]*-[0-9]*) ;; *) fail "hammerspoon tile: range must be <from>-<to> in percent, got '$2'"; return ;; esac
  from=${2%%-*} to=${2#*-}
  case $from$to in *[!0-9]*) fail "hammerspoon tile: range must be <from>-<to> in percent, got '$2'"; return ;; esac
  [ "$from" -lt "$to" ] && [ "$to" -le 100 ] || { fail "hammerspoon tile: range must go up, from 0 to 100, got '$2'"; return; }
  file_managed_block "$HOME/.hammerspoon/tiles" 644 "# >>> [$1]
$1 $from $to
# <<< [$1]"
  hs_config_changed
}
