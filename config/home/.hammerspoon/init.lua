-- Hammerspoon's entry point, linked from the dotfiles repo by dot.
-- One file per automation, loaded here; review each one like code.
require("windows")
-- A live update can precede the first apply that links this module.
local target = hs.fs.symlinkAttributes(hs.configdir .. "/startup.lua", "target")
if target == os.getenv("HOME") .. "/.local/share/dotfiles/live/config/home/.hammerspoon/startup.lua" then
  require("startup")
end
