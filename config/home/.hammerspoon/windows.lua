-- Window tiling: each shortcut puts the focused window in a range of its
-- screen's width. The shortcuts and ranges come from ~/.hammerspoon/tiles,
-- which dot writes from `hammerspoon tile` lines in config/windows.conf:
-- one "<combo> <from> <to>" per line (cmd+shift+opt+left 0 30), in percent.

local checked, enabled = pcall(hs.accessibilityState, false)
if not checked or type(enabled) ~= "boolean" then
  print("windows: Accessibility unverified")
elseif not enabled then
  print("windows: Allow Hammerspoon in System Settings → Privacy & Security → Accessibility")
end

hs.window.animationDuration = 0

local mods = { cmd = "cmd", opt = "alt", ctrl = "ctrl", shift = "shift" }

-- A manually edited line may contain arbitrary text. Only echo known
-- shortcut names, never the original line or a raw Hammerspoon error.
local function shortcutName(combo)
  local key = combo:match("%+([a-z]+)$")
  if not key then return "a shortcut" end
  local named = {left=true, right=true, up=true, down=true, space=true, ["return"]=true, enter=true}
  if #key > 1 and not named[key] then return "a shortcut" end
  for modifier in combo:gmatch("([^+]+)%+") do
    if not mods[modifier] then return "a shortcut" end
  end
  return combo
end

local function tile(combo, from, to)
  local parts = {}
  for part in combo:gmatch("[^+]+") do table.insert(parts, mods[part] or part) end
  local key = table.remove(parts)
  local ok, binding = pcall(hs.hotkey.bind, parts, key, function()
    local win = hs.window.focusedWindow()
    if win then win:moveToUnit(hs.geometry.rect(from / 100, 0, (to - from) / 100, 1)) end
  end)
  if not ok or not binding then
    print("windows: Could not register " .. shortcutName(combo))
  end
end

local file = io.open(hs.configdir .. "/tiles")
if not file then
  print("windows: Cannot read ~/.hammerspoon/tiles. Run dot check windows.")
  return
end

local invalid = false
while true do
  local line, err = file:read("*l")
  if not line then
    if err then print("windows: Cannot read all shortcuts. Check file access.") end
    break
  end
  if not line:match("^%s*#") and not line:match("^%s*$") then
    local combo, from, to = line:match("^(%S+) (%d+) (%d+)$")
    from, to = tonumber(from), tonumber(to)
    if combo and from < to and to <= 100 then
      tile(combo, from, to)
    else
      invalid = true
    end
  end
end
file:close()
if invalid then print("windows: Skipped invalid shortcut entries. Run dot check windows.") end
