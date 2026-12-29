-- Run the real module with no desktop, IPC, or system permissions.
local module, config, test = arg[1], arg[2], arg[3]
local function loadWindows(permission, failure)
  local messages, keys, moved = {}, {}, {}
  local checks, prompt = 0, nil
  local window = {moveToUnit = function(_, rect) table.insert(moved, rect) end}
  local hs = {
    configdir = config,
    accessibilityState = function(request)
      checks, prompt = checks + 1, request
      if permission == "error" then error("PRIVATE_FIXTURE") end
      return permission
    end,
    window = {focusedWindow = function() return window end},
    geometry = {rect = function(...) return {...} end},
    hotkey = {bind = function(mods, key, callback)
      table.insert(keys, table.concat(mods, "+") .. "+" .. key)
      if key == "PRIVATE_FIXTURE" then error("PRIVATE_FIXTURE") end
      if #keys == 2 then
        if failure == "reject" then return nil end
        if failure == "throw" then error("PRIVATE_FIXTURE") end
      end
      callback()
      return {}
    end},
  }
  if permission == "missing" then hs.accessibilityState = nil end
  local environment = setmetatable({
    hs = hs,
    io = failure == "partial" and {open = function()
      local first = true
      return {
        read = function()
          if first then first = false; return "cmd+opt+left 0 25" end
          return nil, "PRIVATE_FIXTURE"
        end,
        close = function() end,
      }
    end} or io,
    print = function(message) table.insert(messages, message) end,
  }, {__index = _G})
  assert(loadfile(module, "t", environment))()
  local output = table.concat(messages, "\n")
  assert(not output:find("PRIVATE_FIXTURE", 1, true), "raw error or file content exposed")
  return output, keys, moved, checks, prompt
end

if test == "bindings" then
  local output, keys, moved = loadWindows(true)
  assert(output == "" and #keys == 6 and #moved == 6)
  assert(keys[1] == "cmd+alt+left" and keys[6] == "cmd+shift+alt+right")
  assert(moved[1][3] == 0.25 and moved[6][1] == 0.8)
  for _, failure in ipairs({"reject", "throw"}) do
    output, keys, moved = loadWindows(true, failure)
    assert(output:find("cmd+opt+up", 1, true), "failed shortcut not identified")
    assert(not output:find("left") and not output:find("right"))
    assert(#keys == 6 and #moved == 5 and moved[5][1] == 0.8)
  end
elseif test == "permission" then
  for _, permission in ipairs({true, false, "error", "missing"}) do
    local output, keys, _, checks, prompt = loadWindows(permission)
    assert(#keys == 6)
    if permission ~= "missing" then
      assert(checks == 1 and prompt == false, "expected one passive Accessibility check")
    end
    if permission == true then assert(output == "")
    elseif permission == false then assert(output:find("Privacy & Security", 1, true))
    else assert(output:find("unverified") and not output:find("System Settings")) end
  end
elseif test == "file" then
  local path = config .. "/tiles"
  local file = assert(io.open(path, "a"))
  file:write("PRIVATE_FIXTURE\ncmd+PRIVATE_FIXTURE 5 25\n")
  file:close()
  local output, keys = loadWindows(true)
  assert(output:find("invalid") and #keys == 7, "partial load must be visible")
  output, keys = loadWindows(true, "partial")
  assert(output:find("Cannot read all") and #keys == 1)
  assert(os.remove(path))
  assert(loadWindows(true):find("Cannot read"))
else
  error("unknown fixture")
end
