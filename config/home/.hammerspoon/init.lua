-- Hammerspoon's entry point, linked from the dotfiles repo by dot.
-- One file per automation, loaded here; review each one like code.
if not hs.autoLaunch() then
  hs.autoLaunch(true)
end

require("windows")
