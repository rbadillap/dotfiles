# Hammerspoon (desktop automation in Lua): https://www.hammerspoon.org.
# Installed from config/apps.conf; it needs Accessibility permission once
# (manual).

# hammerspoon config <linked>   ~/.hammerspoon/init.lua and each automation
# it loads (windows.lua) are links to this repo's config/home/.hammerspoon/.
# Full and file checks report the process separately from the configured
# shortcuts. Test window movement manually.
# Apply restarts Hammerspoon after link or shortcut changes and opens it
# if stopped. The config enables Launch on Login when loaded.
hammerspoon_config() {
  if [ "$#" != 1 ] || [ "$1" != linked ]; then
    # shellcheck disable=SC2034 # An invalid declaration cannot authorize removals.
    HS_INVALID=1
    fail "hammerspoon config: expected linked"
    return
  fi
  for f in init.lua windows.lua; do
    link "config/home/.hammerspoon/$f" "$HOME/.hammerspoon/$f"
  done
  # shellcheck disable=SC2034 # Read by hs_start after all shortcuts are written.
  HS_LINKED=1
  # shellcheck disable=SC2034 # Defer the restart until hs_start.
  if [ "$DOT_CHANGED" = 1 ]; then HS_LINK_CHANGED=1; fi
}

# hammerspoon tile <combo> <from>-<to>   the shortcut puts the focused window
# in that range of the screen's width, in percent: 0-30 is the left 30%.
# Use cmd+opt+left or cmd+shift+opt+up. Change the range to resize, edit
# the combo to rename, or delete the declaration to remove a shortcut.
# Check windows first. Apply windows or the full config to reconcile removals.
# A single tile only adds or updates that shortcut. Restore its declaration
# and apply again to undo a removal. Repair ambiguous markers at the reported
# lines in ~/.hammerspoon/tiles before retrying.
hammerspoon_tile() {
  # Queue only safe fields. The same parser checks both sources for valid
  # identities, ranges and conflicts before touching the destination.
  if [ "$#" != 2 ]; then
    echo invalid >> "$HS_WORK/desired"
    return
  fi
  case $1 in ''|*[!a-z+]*) echo invalid >> "$HS_WORK/desired"; return ;; esac
  case $2 in ''|*[!0-9-]*) echo invalid >> "$HS_WORK/desired"; return ;; esac
  printf '%s %s %s\n' "$HS_SOURCE" "$1" "$2" >> "$HS_WORK/desired"
  if [ "$HS_SOURCE" = selected ]; then HS_TILES=$((HS_TILES + 1)); fi
}
