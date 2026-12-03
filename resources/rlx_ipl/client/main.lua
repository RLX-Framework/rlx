-- RLX IPL (client): applies the state decided by the server (global meta
-- "rlx_ipl:state"): IPLs loaded or removed, interior sets.
--
-- For this player only (an instanced interior, a cutscene):
--   lsmp.emit("rlx_ipl:local", id, true|false)

if lsmp.gameType() ~= "MP" then return end

local byId = {}
for _, e in ipairs(IplCatalog) do byId[e.id] = e end

local function native(names, ...)
  for _, name in ipairs(type(names) == "table" and names or { names }) do
    local ok, f = pcall(function() return _ENV[name] end)
    if ok and type(f) == "function" then
      local res = table.pack(pcall(f, ...))
      if res[1] then return true, table.unpack(res, 2, res.n) end
      return false
    end
  end
  return false
end

local applied = {}     -- id -> true/false (last state applied)
local localOverride = {}
local state = { active = {}, sets = {} }

-- The interior's id (0 while the game does not know it yet: retried).
local interiors = {}
local function interiorOf(e)
  if interiors[e.id] then return interiors[e.id] end
  local ok, id = native("getInteriorAtCoords", e.interior.x, e.interior.y, e.interior.z)
  if ok and id and id ~= 0 then interiors[e.id] = id; return id end
  return nil
end

local function applySets(e, on)
  if not e.interior then return true end
  local interior = interiorOf(e)
  if not interior then return false end
  local custom = state.sets and state.sets[e.id] or {}
  local done = {}
  for _, set in ipairs(e.sets or {}) do
    local want = on and custom[set] ~= false
    done[set] = true
    if want then native({ "activateInteriorEntitySet", "enableInteriorProp" }, interior, set)
    else native({ "deactivateInteriorEntitySet", "disableInteriorProp" }, interior, set) end
  end
  -- Sets added in game (/ipl set) that are not in the catalogue.
  for set, v in pairs(custom) do
    if not done[set] then
      if on and v then native({ "activateInteriorEntitySet", "enableInteriorProp" }, interior, set)
      else native({ "deactivateInteriorEntitySet", "disableInteriorProp" }, interior, set) end
    end
  end
  native("refreshInterior", interior)
  return true
end

local pendingSets = {}
local function apply(e, on, force)
  if applied[e.id] == on and not force then return end
  if on then
    for _, n in ipairs(e.remove or {}) do native("removeIpl", n) end
    for _, n in ipairs(e.ipls or {}) do native("requestIpl", n) end
  elseif applied[e.id] ~= nil then
    -- Remove what was loaded and put the previous version back.
    for _, n in ipairs(e.ipls or {}) do native("removeIpl", n) end
    for _, n in ipairs(e.remove or {}) do native("requestIpl", n) end
  end
  applied[e.id] = on
  if e.interior and not applySets(e, on) then pendingSets[e.id] = on end
end

local function wanted(e)
  if localOverride[e.id] ~= nil then return localOverride[e.id] end
  return state.active and state.active[e.id] == true
end

local function applyAll(force)
  for _, e in ipairs(IplCatalog) do apply(e, wanted(e), force) end
end

local function readState()
  local ok, v = pcall(lsmp.getGlobalMeta, "rlx_ipl:state")
  if ok and type(v) == "table" then state = v end
end

lsmp.on("metaChange", function(scope, target, key)
  if key ~= "rlx_ipl:state" then return end
  readState()
  applyAll(true)
end, { scope = "global", key = "rlx_ipl:state" })

lsmp.on("rlx_ipl:local", function(id, on)
  local e = byId[tostring(id)]
  if not e then return end
  localOverride[e.id] = on
  apply(e, on == true)
end)

lsmp.onServer("rlx_ipl:print", function(lines)
  for _, l in ipairs(lines or {}) do lsmp.log(l) end
end)

-- At start, then the sets of interiors the game did not know yet.
lsmp.createThread(function()
  readState()
  applyAll(false)
  for _ = 1, 20 do
    lsmp.wait(3000)
    if not next(pendingSets) then break end
    for id, on in pairs(pendingSets) do
      if applySets(byId[id], on) then pendingSets[id] = nil end
    end
  end
end)

-- On the first spawn the world is loaded: one more pass.
local spawned = false
lsmp.on("playerSpawn", function(pid)
  if spawned or pid ~= lsmp.getLocalPlayer() then return end
  spawned = true
  lsmp.wait(1500)
  applyAll(true)
end)
