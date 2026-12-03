-- RLX: targeting options ("target").
-- The player aims at an entity (Alt, rlx_target): the options that
-- match it show up, the server checks everything again before calling the
-- resource that added it.
--
--   RLX.AddTarget({
--     id = "refuel", label = "Refuel", description = "...",
--     type = "vehicle" | "ped" | "player" | "object",
--     optional (required for map objects)
--     vehicle: only RLX ones (with a registered plate)
--     distance = 2.5,
--     job = "police" | { police = 2 }, gang = ..., onDuty = true, item = "lockpick",
--     order = 10,
--     ped = "shopkeeper",           -- only this RLX NPC (RLX.AddPed id; type "ped" by default)
--     prop = "stall_1",              -- only this RLX prop (RLX.AddProp id; type "object" by default)
--     meta = { key = "myres:kind", value = "atm" },   -- only entities with this meta
--   }, function(source, info) end)
--
-- info = { netId?, player?, model, coords, plate? }. An entity LS:MP does not
-- synchronize (vending machine, pump: map scenery) has no
-- netId: the resource receives its model and position.

Targets = { list = {}, version = 0 }

-- "zone": a place (counter, desk, door): coords + radius; aim at
-- anything inside (even the map scenery).
local TYPES = { vehicle = true, ped = true, player = true, object = true, zone = true }

local function access(v)
  if type(v) == "string" then return { [v] = 0 } end
  if type(v) ~= "table" then return nil end
  local out = {}
  for k, x in pairs(v) do
    if type(k) == "string" then out[k] = Util.toInt(x) or 0 elseif type(x) == "string" then out[x] = 0 end
  end
  return next(out) and out or nil
end

local function modelHash(m)
  if type(m) == "number" then return math.tointeger(m) and (m & 0xFFFFFFFF) or nil end
  if type(m) == "string" and m ~= "" then return lsmp.hash(m:lower()) end
  return nil
end

-- Only the entities carrying a meta value: ped = "shopkeeper" (an RLX.AddPed
-- NPC), or meta = { key = "myres:kind", value = "atm" } (value nil: any).
local function metaFilter(def)
  if def.ped ~= nil then return { key = "rlx:ped", value = tostring(def.ped) } end
  if def.prop ~= nil then return { key = "rlx:prop", value = tostring(def.prop) } end
  if type(def.meta) == "table" and type(def.meta.key) == "string" then return { key = def.meta.key, value = def.meta.value } end
  return nil
end

local function changed()
  Targets.version = Targets.version + 1
  lsmp.emitAllClients("rlx:targetsChanged", Targets.version)
end

function Targets.register(def, resource)
  if type(def) ~= "table" or def.id == nil then return false, "invalid option" end
  if def.ped ~= nil and def.type == nil then def.type = "ped" end
  if def.prop ~= nil and def.type == nil then def.type = "object" end
  if not TYPES[def.type] then return false, "invalid type: vehicle, ped, player, object or zone" end
  local zone = def.type == "zone" and Util.vec(def.coords) or nil
  if def.type == "zone" and not zone then return false, "zone: coords expected" end
  local models
  if type(def.models) == "table" then
    models = {}
    for _, m in ipairs(def.models) do
      local h = modelHash(m)
      if h then models[#models + 1] = h end
    end
    if #models == 0 then models = nil end
  end
  local key = tostring(resource) .. ":" .. tostring(def.id)
  Targets.list[key] = {
    key = key, id = tostring(def.id), resource = resource, type = def.type,
    label = tostring(def.label or def.id):sub(1, 64),
    description = def.description and tostring(def.description):sub(1, 160) or nil,
    icon = def.icon and tostring(def.icon):sub(1, 32) or nil,
    models = models, owned = def.owned == true and true or nil,
    distance = math.min(Util.toNumber(def.distance) or 2.5, 10.0),
    job = access(def.job), gang = access(def.gang), onDuty = def.onDuty == true,
    item = type(def.item) == "string" and def.item or nil,
    order = Util.toInt(def.order) or 100,
    coords = zone, radius = zone and math.min(Util.toNumber(def.radius) or 1.5, 15.0) or nil,
    meta = metaFilter(def),
  }
  changed()
  return true
end

function Targets.unregister(id, resource)
  local key = tostring(resource) .. ":" .. tostring(id)
  if not Targets.list[key] then return false end
  Targets.list[key] = nil
  changed()
  return true
end

function Targets.unregisterResource(resource)
  local any = false
  for key, t in pairs(Targets.list) do
    if t.resource == resource then Targets.list[key] = nil; any = true end
  end
  if any then changed() end
end

-- What clients receive (everything: each one filters for its player, the server checks again).
function Targets.forClient()
  local out = {}
  for _, t in pairs(Targets.list) do
    out[#out + 1] = {
      key = t.key, type = t.type, label = t.label, description = t.description, icon = t.icon,
      models = t.models, owned = t.owned, distance = t.distance, job = t.job, gang = t.gang,
      onDuty = t.onDuty, item = t.item, order = t.order, coords = t.coords, radius = t.radius, meta = t.meta,
    }
  end
  table.sort(out, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.label < b.label end)
  return { version = Targets.version, list = out }
end

local function hasModel(t, model)
  if not t.models then return true end
  for _, h in ipairs(t.models) do if h == model then return true end end
  return false
end

local function allowed(P, t)
  if t.job or t.gang then
    local okJob = t.job and t.job[P.job] ~= nil and P.jobGrade >= t.job[P.job]
    local okGang = t.gang and t.gang[P.gang] ~= nil and P.gangGrade >= t.gang[P.gang]
    if not okJob and not okGang then return false end
    local def = Registry.jobs[P.job]
    if okJob and t.onDuty and def and def.duty and not P.onDuty then return false end
  end
  if t.item and P:getItemCount(t.item) < 1 then return false end
  return true
end

-- The player picks an option. info = { netId, player, model, coords }.
function Targets.run(src, key, info)
  local P = Players[src]
  local t = Targets.list[key]
  if not P or not t or P:isDead() or type(info) ~= "table" then return false, E("job_action_denied") end
  if not allowed(P, t) then return false, E("job_action_denied") end
  local ped = lsmp.getPlayerPed(src)
  local here = ped and lsmp.getEntityCoords(ped)
  if not here then return false end
  local out = {}
  local where
  if t.type == "zone" then
    -- The aimed point must be in the zone, and the player close enough.
    local aim = Util.vec(info.coords)
    if not aim or Util.distance(aim, t.coords) > t.radius + 0.5 then return false, E("job_action_denied") end
    where = t.coords
  elseif t.type == "player" then
    local target = Util.toInt(info.player)
    if not target or target == src or not Players[target] then return false, E("nobody_near") end
    local tp = lsmp.getPlayerPed(target)
    where = tp and lsmp.getEntityCoords(tp)
    out.player = target
    out.netId = tp
  else
    local netId = Util.toInt(info.netId)
    if netId then
      if not lsmp.entityExists(netId) or lsmp.getEntityType(netId) ~= t.type then return false, E("job_action_denied") end
      out.netId = netId
      out.model = lsmp.getEntityModel(netId)
      where = lsmp.getEntityCoords(netId)
      if t.type == "vehicle" then out.plate = Vehicles.plateOf(netId) end
    else
      -- Map scenery: only for an option tied to models.
      if not t.models then return false, E("job_action_denied") end
      out.model = Util.toInt(info.model) and (Util.toInt(info.model) & 0xFFFFFFFF) or nil
      where = Util.vec(info.coords)
    end
  end
  if out.model and not hasModel(t, out.model) then return false, E("job_action_denied") end
  if t.meta then
    local okM, v = false, nil
    if out.netId then okM, v = pcall(lsmp.getEntityMeta, out.netId, t.meta.key) end
    if not okM or v == nil or v == lsmp.null or (t.meta.value ~= nil and v ~= t.meta.value) then return false, E("job_action_denied") end
  end
  if t.owned and not out.plate then return false, E("stash_no_vehicle") end
  if not where or Util.distance(here, where) > t.distance + (t.radius or 0) + 3.0 then return false, E("stash_too_far") end
  out.coords = Util.vec(where)
  local data, why = Hooks.run("target", { source = src, option = t.key, info = out }, { "option", "info" })
  if not data then return false, why or E("job_action_denied") end
  lsmp.emit("rlx:target:" .. t.key, src, out)
  lsmp.emit("rlx:targetUsed", src, t.key, out)
  return true
end
