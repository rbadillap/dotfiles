-- Only a fresh, explicit apply can change Launch on Login. A normal launch
-- or reload, including at login, has no preference to enforce.
local dir = hs.configdir .. "/.dot-startup/"
local watcher

-- dot update can change a module without changing its link.
local function modules()
  local versions = {}
  for _, name in ipairs({ "init.lua", "startup.lua", "windows.lua" }) do
    local attr = hs.fs.attributes(hs.configdir .. "/" .. name)
    if attr then versions[#versions + 1] = attr.ino .. ":" .. attr.modification end
  end
  return table.concat(versions, ",")
end
local loaded = modules()

local function reconcile(want, active)
  if want == "keep" then return "same" end
  local enabled = want == "true"
  local current = hs.autoLaunch()
  if type(current) ~= "boolean" then return "failed" end
  if current == enabled then return "same" end
  if not active() then return "failed" end
  hs.autoLaunch(enabled)
  return hs.autoLaunch() == enabled and "changed" or "failed"
end

local function apply(onLoad)
  local ready = hs.fs.attributes(dir .. "ready")
  local path = dir .. (ready and "ready" or "request")
  local request = hs.fs.attributes(path)
  if not request or request.mode ~= "file" then return end
  local function active()
    local current = hs.fs.attributes(path)
    return current and current.ino == request.ino and math.abs(os.time() - request.modification) <= 10
  end
  if not active() then return end
  local file = io.open(path)
  if not file then return end
  local want, reload = file:read("a"):match("^(%a+) (%a+)\n$")
  file:close()
  if want ~= "true" and want ~= "false" and want ~= "keep" then return end

  -- Only the new Lua environment should acknowledge a reload.
  if reload ~= "none" and reload ~= "reload" and reload ~= "compare" then return end
  if not onLoad and not ready and (reload == "reload" or (reload == "compare" and modules() ~= loaded)) then
    if not os.rename(path, dir .. "ready") then return end
    watcher:stop()
    hs.reload()
    return
  end
  local ok, result = pcall(reconcile, want, active)
  if active() then os.rename(path, dir .. (ok and result or "failed")) end
end

watcher = hs.pathwatcher.new(hs.configdir, function() apply(false) end):start()
apply(true)
return watcher
