-- RLX IPL (server): decides which IPLs and sets are loaded, for everyone.
-- The state is an LS:MP global meta: every player receives it on arrival and
-- on each change, without sending anything by hand (no events to send again,
-- no player forgotten). Changes made in game (/ipl) are kept
-- (lsmp.storage).
--
-- API for other server resources:
--   lsmp.call("rlx_ipl:set", id, true|false)
--   lsmp.call("rlx_ipl:setEntitySet", id, "setName", true|false)
--   lsmp.call("rlx_ipl:list") -> { { id, label, group, active }, ... }

local META = "rlx_ipl:state"
local byId = {}
for _, e in ipairs(IplCatalog) do byId[e.id] = e end

-- Choices made in game: { active = { id = bool }, sets = { id = { name = bool } } }.
local saved = { active = {}, sets = {} }
local function loadSaved()
  local ok, v = pcall(lsmp.storage.get, "state")
  if ok and type(v) == "table" then
    saved.active = type(v.active) == "table" and v.active or {}
    saved.sets = type(v.sets) == "table" and v.sets or {}
  end
end
local function save()
  pcall(lsmp.storage.set, "state", { active = saved.active, sets = saved.sets })
end

local function isActive(e)
  if saved.active[e.id] ~= nil then return saved.active[e.id] == true end
  if IplConfig.overrides[e.id] ~= nil then return IplConfig.overrides[e.id] == true end
  return IplConfig.groups[e.group] == true and not e.off
end

local function publish()
  local active = {}
  for _, e in ipairs(IplCatalog) do active[e.id] = isActive(e) end
  local ok, err = pcall(lsmp.setGlobalMeta, META, { active = active, sets = saved.sets })
  if not ok then lsmp.warn("[rlx_ipl] state not published: " .. tostring(err)) end
end

local function setActive(id, on)
  local e = byId[tostring(id)]
  if not e then return false, IplT("unknown", id) end
  saved.active[e.id] = on == true
  save()
  publish()
  lsmp.emit("rlx_ipl:changed", e.id, on == true)
  return true
end

local function setEntitySet(id, set, on)
  local e = byId[tostring(id)]
  if not e or not e.interior then return false, IplT("unknown_interior", id) end
  if type(set) ~= "string" or set == "" or #set > 64 then return false, IplT("bad_set") end
  saved.sets[e.id] = saved.sets[e.id] or {}
  saved.sets[e.id][set] = on == true
  save()
  publish()
  return true
end

lsmp.onCall("rlx_ipl:set", function(caller, id, on)
  if caller ~= nil then return nil end -- server resources only
  return setActive(id, on)
end)
lsmp.onCall("rlx_ipl:setEntitySet", function(caller, id, set, on)
  if caller ~= nil then return nil end
  return setEntitySet(id, set, on)
end)
lsmp.onCall("rlx_ipl:list", function(caller)
  if caller ~= nil then return nil end
  local out = {}
  for _, e in ipairs(IplCatalog) do out[#out + 1] = { id = e.id, label = e.label, group = e.group, active = isActive(e) } end
  return out
end)

---------------------------------------------------------------------------
-- /ipl (console, admin panel, or chat for admins)
---------------------------------------------------------------------------

local function reply(source, text)
  lsmp.log("[rlx_ipl] " .. text)
  if source then lsmp.emitClient(source, "rlx:notify", text, "info", 8000) end
end

lsmp.perms.declare(IplConfig.permission, IplT("perm"))

lsmp.registerCommand("ipl", {
  help = IplT("help"),
  permission = IplConfig.permission,
}, function(args, raw, source)
  local cmd = (args[1] or "list"):lower()
  if cmd == "list" then
    local lines = {}
    for _, e in ipairs(IplCatalog) do
      if not args[2] or e.group == args[2] then
        lines[#lines + 1] = (isActive(e) and "[x] " or "[ ] ") .. e.id .. " (" .. e.group .. ") " .. e.label
      end
    end
    for _, l in ipairs(lines) do lsmp.log(l) end
    if source then reply(source, IplT("listed", #lines)) end
    if source then lsmp.emitClient(source, "rlx_ipl:print", lines) end
  elseif (cmd == "on" or cmd == "off") and args[2] then
    local ok, err = setActive(args[2], cmd == "on")
    reply(source, ok and IplT(cmd == "on" and "loaded" or "removed", args[2]) or err)
  elseif cmd == "group" and args[2] and args[3] then
    local n = 0
    for _, e in ipairs(IplCatalog) do
      if e.group == args[2] then saved.active[e.id] = args[3] == "on"; n = n + 1 end
    end
    save(); publish()
    reply(source, IplT("group", n, args[2], args[3]))
  elseif cmd == "set" and args[2] and args[3] then
    local ok, err = setEntitySet(args[2], args[3], (args[4] or "on") == "on")
    reply(source, ok and IplT("set", args[3], args[4] or "on") or err)
  elseif cmd == "reset" then
    saved.active, saved.sets = {}, {}
    save(); publish()
    reply(source, IplT("reset"))
  else
    reply(source, IplT("help"))
  end
end)

loadSaved()
publish()
local n = 0
for _, e in ipairs(IplCatalog) do if isActive(e) then n = n + 1 end end
lsmp.log(("[rlx_ipl] %d of %d entries loaded"):format(n, #IplCatalog))