# Dock settings.

# dock visibility <always|autohide|hidden>
# hidden: autohide with a very long delay, so it never appears on hover.
dock_visibility() {
  case $1 in
    always|autohide)
      hide=true
      if [ "$1" = always ]; then hide=false; fi
      default com.apple.dock autohide -bool "$hide" \
        com.apple.dock autohide-delay -unset '(unset)' ;;
    hidden)
      default com.apple.dock autohide -bool true \
        com.apple.dock autohide-delay -float 1000 ;;
    *) fail "dock visibility: expected always, autohide or hidden, got '$1'"; return ;;
  esac
  restart Dock
}
