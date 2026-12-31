-- RLX Doorlock (server): the state of every door (global meta
-- "rlx_doorlock:<id>", applied by every player), who may open it, the doors
-- created in game (saved in this resource's storage), lockpicking.
--
-- API for other server resources:
--   lsmp.call("rlx_doorlock:setLocked", id, true)      -> bool
--   lsmp.call("rlx_doorlock:isLocked", id)             -> bool
--   lsmp.call("rlx_doorlock:add", def)                 -> id   (a door for a house, a heist...)
--   lsmp.call("rlx_doorlock:remove", id)               -> bool
--   lsmp.call("rlx_doorlock:get", id) / ("rlx_doorlock:list")
--   lsmp.on("rlx_doorlock:changed", function(id, locked, source) end)

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  items = "A lockpick can break.",
})

local T = RLX.Translator(Locales)
lsmp.perms.declare(DoorConfig.permission, T("perm"))

local doors = {}      -- [id] = door
local autoTimers = {} -- [id] = token

local function key(id) return "rlx_doorlock:" .. id end
local function isLocked(id) return lsmp.getGlobalMeta(key(id)) == true end

local function vec(c)
  if type(c) ~= "table" then return nil end
  local x, y, z = tonumber(c.x or c[1]), tonumber(c.y or c[2]), tonumber(c.z or c[3])
  if not x or not y or not z then return nil end
  return { x = x + 0.0, y = y + 0.0, z = z + 0.0 }
end

local function list(v)
  if v == nil or v == "" then return nil end
  if type(v) == "string" then
    local out = {}
    for name in v:gmatch("[^,%s]+") do out[#out + 1] = name end
    return #out > 0 and out or nil
  end
  if type(v) == "table" then
    local out = {}
    for _, s in ipairs(v) do out[#out + 1] = tostring(s) end
    return #out > 0 and out or nil
  end
end

-- A clean door, or nil and the reason.
local function clean(def, source)
  if type(def) ~= "table" then return nil, "door definition expected" end
  local id = def.id ~= nil and tostring(def.id) or nil
  if not id or not id:match("^[%w_%-%.]+$") or #id > 48 then return nil, "id: letters, digits, _ - . (48 max)" end
  local leaves = {}
  for _, d in ipairs(type(def.doors) == "table" and def.doors or {}) do
    local c = vec(d.coords)
    local model = d.model
    if type(model) == "string" then model = model ~= "" and model or nil
    elseif model ~= nil then model = math.tointeger(tonumber(model)) end
    if not c or not model then return nil, "each door needs model and coords" end
    leaves[#leaves + 1] = { model = model, coords = c }
  end
  if #leaves == 0 or #leaves > 4 then return nil, "1 to 4 door leaves" end
  local cx, cy, cz = 0, 0, 0
  for _, l in ipairs(leaves) do cx, cy, cz = cx + l.coords.x, cy + l.coords.y, cz + l.coords.z end
  local n = #leaves
  local center = { x = cx / n, y = cy / n, z = cz / n }
  -- The middle of the door, measured by /doorcreate (not its hinge): kept if
  -- it stands next to the leaves.
  local given = vec(def.center)
  if given and math.abs(given.x - center.x) + math.abs(given.y - center.y) + math.abs(given.z - center.z) <= 3.0 then center = given end
  return {
    id = id, label = def.label and tostring(def.label) or id, doors = leaves,
    center = center,
    locked = def.locked ~= false,
    job = list(def.job), onDuty = def.onDuty == true, minGrade = math.tointeger(tonumber(def.minGrade)),
    item = def.item ~= "" and def.item or nil, citizenids = list(def.citizenids), permission = def.permission,
    autoLock = math.tointeger(tonumber(def.autoLock)), lockpick = def.lockpick ~= false,
    distance = tonumber(def.distance) or DoorConfig.distance,
    source = source or "config",
  }
end

-- Who has the key.
local function allowed(src, door)
  if door.permission and RLX.HasPermission(src, door.permission) then return true end
  local x = RLX.GetPlayer(src)
  if not x then return false end
  local open = not door.job and not door.item and not door.citizenids and not door.permission
  if open then return true end
  if door.job then
    local job, gang = x.job or {}, x.gang or {}
    for _, name in ipairs(door.job) do
      if job.name == name then
        if (not door.onDuty or job.onDuty) and (not door.minGrade or (tonumber(job.grade) or 0) >= door.minGrade) then return true end
      elseif gang.name == name then
        if not door.minGrade or (tonumber(gang.grade) or 0) >= door.minGrade then return true end
      end
    end
  end
  if door.citizenids then
    for _, cid in ipairs(door.citizenids) do if cid == x.citizenid then return true end end
  end
  if door.item and x.getItemCount(door.item) > 0 then return true end
  return false
end

local toggle -- below

-- Its point: "[E] Lock / Unlock" for the key holders. The state ("Locked" /
-- "Open") is written by each client at the middle of the door.
local function points(door, first)
  local locked = isLocked(door.id)
  -- Only a job / gang key: the others do not even see the prompt.
  local onlyJobs = door.job and not door.item and not door.citizenids and not door.permission
  local def = { id = "door_" .. door.id, coords = door.center, radius = door.distance, distance = 6.0,
    text = locked and T("unlock") or T("lock"), job = onlyJobs and door.job or nil, onDuty = onlyJobs and door.onDuty or nil,
    minGrade = onlyJobs and door.minGrade or nil, onFoot = true }
  if first then
    RLX.AddPoint(def, function(source, action) if action == "press" then toggle(source, door.id) end end)
  else
    RLX.AddPoint(def)
  end
end

local function setLocked(id, locked, source)
  local door = doors[id]
  if not door then return false end
  locked = locked == true
  lsmp.setGlobalMeta(key(id), locked)
  points(door, false)
  autoTimers[id] = nil
  if not locked and door.autoLock and door.autoLock > 0 then
    local token = {}
    autoTimers[id] = token
    lsmp.createThread(function()
      lsmp.wait(door.autoLock * 1000)
      if autoTimers[id] == token and doors[id] and not isLocked(id) then setLocked(id, true) end
    end)
  end
  -- The click of the lock for the players around.
  for _, p in ipairs(RLX.GetPlayersInRadius(door.center, 15.0) or {}) do
    lsmp.emitClient(p.source, "rlx_doorlock:sound", door.center, locked)
  end
  lsmp.emit("rlx_doorlock:changed", id, locked, source)
  return true
end

function toggle(source, id)
  local door = doors[id]
  if not door then return end
  if not allowed(source, door) then return RLX.Notify(source, T("no_key"), "error") end
  local locked = not isLocked(id)
  setLocked(id, locked, source)
  lsmp.emitClient(source, "rlx_doorlock:used", door.center)
  RLX.Notify(source, locked and T("locked") or T("unlocked"), "success", 1500)
end

local function add(def, source)
  local door, err = clean(def, source)
  if not door then return nil, err end
  local existed = doors[door.id] ~= nil
  doors[door.id] = door
  if not existed or lsmp.getGlobalMeta(key(door.id)) == nil then lsmp.setGlobalMeta(key(door.id), door.locked) end
  points(door, not existed)
  lsmp.emitAllClients("rlx_doorlock:set", door)
  return door.id
end

local function remove(id)
  local door = doors[id]
  if not door then return false end
  doors[id] = nil
  autoTimers[id] = nil
  RLX.RemovePoint("door_" .. id)
  lsmp.setGlobalMeta(key(id), nil)
  lsmp.emitAllClients("rlx_doorlock:remove", id)
  return true
end

---------------------------------------------------------------------------
-- Doors created in game (saved)
---------------------------------------------------------------------------

local function saved() local s = lsmp.storage.get("doors"); return type(s) == "table" and s or {} end

local function save(def)
  local s = saved()
  s[def.id] = def
  lsmp.storage.set("doors", s)
end

local function unsave(id)
  local s = saved()
  if s[id] == nil then return false end
  s[id] = nil
  lsmp.storage.set("doors", s)
  return true
end

local function nextId(label)
  local base = tostring(label or "door"):lower():gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", ""):sub(1, 30)
  if base == "" then base = "door" end
  local id, n = base, 1
  while doors[id] do n = n + 1; id = base .. "_" .. n end
  return id
end

lsmp.onCall("rlx_doorlock:canManage", function(source) return source ~= nil and RLX.HasPermission(source, DoorConfig.permission) == true end)

lsmp.onCall("rlx_doorlock:create", function(source, input)
  if source == nil then return nil end
  if not RLX.HasPermission(source, DoorConfig.permission) then return { ok = false, err = "permission" } end
  if type(input) ~= "table" then return { ok = false, err = "input" } end
  local def = {
    id = nextId(input.label), label = tostring(input.label or ""):sub(1, 60), doors = input.doors,
    locked = input.locked ~= false, job = list(input.job), item = input.item, autoLock = input.autoLock,
    center = vec(input.center),
  }
  if def.label == "" then def.label = def.id end
  local id, err = add(def, "game")
  if not id then return { ok = false, err = err } end
  save(def)
  local x = RLX.GetPlayer(source)
  RLX.Log("admin", "Door created", (x and x.getName() or ("#" .. source)) .. ": " .. id, "info")
  return { ok = true, id = id, label = def.label }
end)

-- The closest door within 3 m.
local function closest(source)
  local c = RLX.GetPlayerCoords(source)
  if not c then return nil end
  local best, bd
  for _, d in pairs(doors) do
    local dist = math.sqrt((c.x - d.center.x) ^ 2 + (c.y - d.center.y) ^ 2 + (c.z - d.center.z) ^ 2)
    if dist <= 3.0 and (not bd or dist < bd) then best, bd = d, dist end
  end
  return best
end

RLX.RegisterCommand("doorremove", { help = T("remove_help"), permission = DoorConfig.permission, console = false }, function(ctx)
  local d = closest(ctx.source)
  if not d or d.source == "config" and not saved()[d.id] then
    return ctx.reply(d and T("config_door") or T("none_near"), "error")
  end
  unsave(d.id)
  remove(d.id)
  ctx.reply(T("removed", d.label), "success")
end)

RLX.RegisterCommand("doors", { help = T("list_help"), permission = DoorConfig.permission }, function(ctx)
  local names = {}
  for id, d in pairs(doors) do names[#names + 1] = id .. (isLocked(id) and " [X]" or " [ ]") end
  table.sort(names)
  ctx.reply(T("list", #names, table.concat(names, ", ")), "info")
end)

---------------------------------------------------------------------------
-- Lockpicking (Alt on a locked door, with the item)
---------------------------------------------------------------------------

local function doorAt(coords, maxDist)
  local best, bd
  for _, d in pairs(doors) do
    for _, l in ipairs(d.doors) do
      local dist = math.sqrt((coords.x - l.coords.x) ^ 2 + (coords.y - l.coords.y) ^ 2 + (coords.z - l.coords.z) ^ 2)
      if dist <= maxDist and (not bd or dist < bd) then best, bd = d, dist end
    end
  end
  return best
end

local function lockpick(source, info)
  local cfg = DoorConfig.lockpick
  local x = RLX.GetPlayer(source)
  local me = RLX.GetPlayerCoords(source)
  local door = x and me and doorAt(me, 3.0)
  if not door or not door.lockpick then return end
  if not isLocked(door.id) then return x.showNotification(T("not_locked"), "info") end
  if x.getItemCount(cfg.item) < 1 then return end
  if not RLX.ProgressBar(source, { label = T("lockpicking"), duration = cfg.seconds * 1000, anim = { dict = "mini@safe_cracking", clip = "dial_turn_clock_normal" } }) then return end
  me = RLX.GetPlayerCoords(source)
  if not me or doorAt(me, 3.0) ~= door then return end
  if math.random() < cfg.chance then
    setLocked(door.id, false, source)
    x.showNotification(T("picked"), "success")
    lsmp.emit("rlx_doorlock:lockpicked", source, door.id)
  elseif cfg.breakOnFail then
    x.removeItem(cfg.item, 1)
    x.showNotification(T("pick_broke"), "error")
  else
    x.showNotification(T("pick_failed"), "error")
  end
end

local function refreshTarget()
  if not DoorConfig.lockpick.enabled then return end
  local models, seen = {}, {}
  for _, d in pairs(doors) do
    if d.lockpick then
      for _, l in ipairs(d.doors) do
        if not seen[l.model] then seen[l.model] = true; models[#models + 1] = l.model end
      end
    end
  end
  if #models == 0 then return end
  RLX.AddTarget({ id = "doorpick", label = T("target_pick"), type = "object", models = models, item = DoorConfig.lockpick.item, distance = 2.5, order = 50 }, nil)
end

---------------------------------------------------------------------------
-- Start, client list, API
---------------------------------------------------------------------------

lsmp.onCall("rlx_doorlock:list", function()
  local out = {}
  for _, d in pairs(doors) do out[#out + 1] = d end
  return out
end)

lsmp.onCall("rlx_doorlock:setLocked", function(caller, id, locked) if caller ~= nil then return nil end return setLocked(tostring(id), locked) end)
lsmp.onCall("rlx_doorlock:isLocked", function(caller, id) if caller ~= nil then return nil end return isLocked(tostring(id)) end)
lsmp.onCall("rlx_doorlock:add", function(caller, def)
  if caller ~= nil then return nil end
  local id, err = add(def, "api")
  refreshTarget()
  return id or { err = err }
end)
lsmp.onCall("rlx_doorlock:remove", function(caller, id) if caller ~= nil then return nil end return remove(tostring(id)) end)
lsmp.onCall("rlx_doorlock:get", function(caller, id)
  if caller ~= nil then return nil end
  local d = doors[tostring(id)]
  if not d then return nil end
  local out = {}
  for k, v in pairs(d) do out[k] = v end
  out.isLocked = isLocked(d.id)
  return out
end)

lsmp.createThread(function()
  for _, def in ipairs(Doors) do
    local id, err = add(def, "config")
    if not id then lsmp.warn("[rlx_doorlock] door " .. tostring(def.id) .. ": " .. tostring(err)) end
  end
  for _, def in pairs(saved()) do
    local id, err = add(def, "game")
    if not id then lsmp.warn("[rlx_doorlock] saved door " .. tostring(def.id) .. ": " .. tostring(err)) end
  end
  -- The lockpick target: one callback, models refreshed when doors change.
  if DoorConfig.lockpick.enabled then
    RLX.AddTarget({ id = "doorpick", label = T("target_pick"), type = "object", models = { "v_ilev_ph_door01" }, item = DoorConfig.lockpick.item, distance = 2.5, order = 50 },
      function(source, info) lockpick(source, info) end)
    refreshTarget()
  end
end)
