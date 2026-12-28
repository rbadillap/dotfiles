-- Stand in for the app, running the real module against a synthetic API.
local home = os.getenv("HOME") .. "/"
local function read(path)
  local f = io.open(path)
  if not f then return end
  local text = f:read("l")
  f:close()
  return text
end
local function write(path, text, mode)
  local f = assert(io.open(home .. path, mode or "w"))
  f:write(text, "\n")
  f:close()
end
local callback
local changed = read(home .. "updated")
local running = read(home .. "already-open")
local function loadConfig()
  package.loaded.startup = nil
  package.loaded.windows = nil
  package.path = hs.configdir .. "/?.lua"
  dofile(hs.configdir .. "/init.lua")
end
hs = {
  configdir = home .. ".hammerspoon",
  window = {},
  hotkey = { bind = function() end },
  fs = { symlinkAttributes = function(_, key)
    assert(key == "target")
    return home .. ".local/share/dotfiles/live/config/home/.hammerspoon/startup.lua"
  end, attributes = function(path)
    if path:match("%.lua$") then return { ino = 1, modification = changed or 1 } end
    if not running and read(path) then
      local age = tonumber(read(home .. "age") or "0")
      return { mode = "file", ino = 10, modification = os.time() - age }
    end
  end },
  pathwatcher = { new = function(_, fn)
    callback = fn
    return { start = function(self) return self end, stop = function() callback = nil end }
  end },
  reload = function()
    write("effects", "reload", "a")
    assert(not callback)
    loadConfig()
  end,
  autoLaunch = function(want)
    local state = read(home .. "login")
    if want == nil then
      write("calls", "read login", "a")
      if state == "error" then error("unavailable") end
      if state == "unknown" then return nil end
      return state == "true"
    end
    write("effects", "login " .. tostring(want), "a")
    if state ~= "refused" then write("login", tostring(want)) end
    return want -- A successful setter alone cannot establish a change.
  end,
}
loadConfig()
if running then
  running = nil
  if changed then changed = changed .. "new" end
  callback()
end
callback() -- Repeated filesystem events must not replay a request.
