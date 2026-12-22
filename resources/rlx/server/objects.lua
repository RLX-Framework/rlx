-- RLX: living objects in the world (objects module), table rlx_objects.
--
-- A resource describes a kind of object once; RLX does the rest: saving,
-- streaming to the players around, state shared live, interactions checked by
-- the server, models that change with the state, ticks, hooks and events.
--
--   RLX.DefineObject("plant", {
--     model = "prop_weed_01",
--     stages = { { when = { growth = { min = 50 } }, model = "prop_weed_02" } },
--     state = { growth = 0, water = 50 },
--     every = { minutes = 1, run = function(obj) obj.state.growth = obj.state.growth + 1 end },
--     interactions = {
--       { id = "water", label = "Water", item = "water_can", consume = true, run = function(obj, xPlayer) obj.state.water = 100 end },
--       { id = "harvest", label = "Harvest", when = { growth = { min = 100 } }, run = function(obj, xPlayer) obj:remove() end },
--     },
--   })
--   local id = RLX.SpawnObject("plant", coords, { owner = xPlayer.citizenid })
--
-- Objects stay in the database (persist = true, the default) and in memory.
-- Only the ones near a player of the same dimension exist as game entities:
-- thousands of objects cost nothing while nobody is around.
-- The functions of a definition stay in its resource (lib/rlx.lua): RLX
-- sends it local events (rlx:objAction:<res>:<type>:<action>, rlx:objTick:...).

Objects = { types = {}, list = {}, byNet = {}, cells = {}, live = {}, dirty = {}, deleted = {}, pendingMeta = {}, listening = {}, auto = 0, badModels = {}, ticks = 0 }

local function enabled() return Modules.on("objects") end
local cfg = function() return Config.Objects or {} end
local function now() return lsmp.nowMs() end
local CELL = 64.0

DB.SQL.object_upsert = "INSERT INTO rlx_objects (id, type, x, y, z, heading, rotation, dimension, owner, state, data, created, updated) "
  .. "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE type = VALUES(type), x = VALUES(x), y = VALUES(y), z = VALUES(z), "
  .. "heading = VALUES(heading), rotation = VALUES(rotation), dimension = VALUES(dimension), owner = VALUES(owner), state = VALUES(state), "
  .. "data = VALUES(data), updated = VALUES(updated)"
DB.SQL.object_delete = "DELETE FROM rlx_objects WHERE id = ?"
DB.SQL.object_all = "SELECT id, type, x, y, z, heading, rotation, dimension, owner, state, data, created, updated FROM rlx_objects"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_objects (
    id VARCHAR(48) NOT NULL PRIMARY KEY,
    type VARCHAR(48) NOT NULL,
    x DOUBLE NOT NULL,
    y DOUBLE NOT NULL,
    z DOUBLE NOT NULL,
    heading DOUBLE NOT NULL DEFAULT 0,
    rotation VARCHAR(96) NULL,
    dimension INT NOT NULL DEFAULT 0,
    owner VARCHAR(80) NOT NULL DEFAULT '',
    state LONGTEXT NULL,
    data LONGTEXT NULL,
    created BIGINT NOT NULL,
    updated BIGINT NOT NULL,
    KEY by_type (type),
    KEY by_owner (owner)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

---------------------------------------------------------------------------
-- Values
---------------------------------------------------------------------------

local NAME = "^[%w_%-]+$"
local function validName(s, max) return type(s) == "string" and #s > 0 and #s <= (max or 48) and s:match(NAME) ~= nil end

local function modelOf(m)
  if type(m) == "string" and m ~= "" and #m <= 64 then return m end
  local n = Util.toInt(m)
  if n and n ~= 0 then return n end
  return nil
end

-- A state value travels to every client and into the database: plain data only.
local function plain(v, depth)
  local t = type(v)
  if t == "nil" or t == "boolean" or t == "string" then return t ~= "string" or #v <= 512 end
  if t == "number" then return v == v and v ~= math.huge and v ~= -math.huge end
  if t ~= "table" or depth > 4 or getmetatable(v) ~= nil then return false end
  for k, x in pairs(v) do
    if type(k) ~= "string" and math.type(k) ~= "integer" then return false end
    if not plain(x, depth + 1) then return false end
  end
  return true
end

local function encode(v)
  local ok, s = pcall(lsmp.json.encode, Util.wireSafe(v))
  return ok and s or nil
end

local function decode(s)
  if s == nil or s == lsmp.null or s == "" then return nil end
  local ok, v = pcall(lsmp.json.decode, s)
  return ok and type(v) == "table" and v or nil
end

-- when = { growth = { min = 100 }, ripe = true, stage = { "a", "b" } }: every
-- field must match (min / max for numbers, a list: one of its values).
function Objects.matches(state, when)
  if type(when) ~= "table" then return true end
  state = state or {}
  for k, cond in pairs(when) do
    local v = state[k]
    if type(cond) == "table" and (cond.min ~= nil or cond.max ~= nil or cond.is ~= nil) then
      if cond.min ~= nil and (type(v) ~= "number" or v < cond.min) then return false end
      if cond.max ~= nil and (type(v) ~= "number" or v > cond.max) then return false end
      if cond.is ~= nil and v ~= cond.is then return false end
    elseif type(cond) == "table" then
      local any = false
      for _, x in ipairs(cond) do if v == x then any = true; break end end
      if not any then return false end
    elseif v ~= cond then
      return false
    end
  end
  return true
end

---------------------------------------------------------------------------
-- Snapshots and the cells of the map
---------------------------------------------------------------------------

local function snapshot(o)
  return {
    id = o.id, type = o.type, coords = { x = o.coords.x, y = o.coords.y, z = o.coords.z }, heading = o.heading,
    rotation = o.rotation and { x = o.rotation.x, y = o.rotation.y, z = o.rotation.z } or nil,
    dimension = o.dimension, owner = o.owner, state = Util.deepCopy(o.state), data = Util.deepCopy(o.data),
    netId = o.netId, created = o.created, updated = o.updated,
  }
end
Objects.snapshot = snapshot

local function cellKey(dim, x, y) return dim .. ":" .. math.floor(x / CELL) .. ":" .. math.floor(y / CELL) end

local function index(o)
  local key = cellKey(o.dimension or 0, o.coords.x, o.coords.y)
  if o.cell == key then return end
  if o.cell and Objects.cells[o.cell] then Objects.cells[o.cell][o.id] = nil end
  Objects.cells[key] = Objects.cells[key] or {}
  Objects.cells[key][o.id] = true
  o.cell = key
end

local function unindex(o)
  if o.cell and Objects.cells[o.cell] then
    Objects.cells[o.cell][o.id] = nil
    if next(Objects.cells[o.cell]) == nil then Objects.cells[o.cell] = nil end
  end
  o.cell = nil
end

---------------------------------------------------------------------------
-- Saving (every few seconds, in one go)
---------------------------------------------------------------------------

local function markSave(o)
  if o.persist then Objects.dirty[o.id] = true end
end

function Objects.flush()
  if not DB.ready then return end
  local ids = {}
  for id in pairs(Objects.dirty) do ids[#ids + 1] = id end
  Objects.dirty = {}
  for _, id in ipairs(ids) do
    local o = Objects.list[id]
    if o and o.persist then
      local r = o.rotation and encode(o.rotation) or lsmp.null
      local res, err = DB.run("object_upsert", { o.id, o.type, o.coords.x, o.coords.y, o.coords.z, o.heading or 0.0, r, o.dimension or 0,
        o.owner or "", encode(o.state) or "{}", o.data and encode(o.data) or lsmp.null, o.created, o.updated })
      if not res then
        Objects.dirty[id] = true
        lsmp.warn("[RLX] object " .. id .. " not saved: " .. tostring(err))
      end
    end
  end
  local gone = Objects.deleted
  Objects.deleted = {}
  for id in pairs(gone) do DB.run("object_delete", { id }) end
end

---------------------------------------------------------------------------
-- The entity of an object
---------------------------------------------------------------------------

local function typeOf(o) return Objects.types[o.type] end

-- The model for this state: the first stage that matches, otherwise the type's.
local function modelFor(t, o)
  for _, s in ipairs(t.stages or {}) do
    if Objects.matches(o.state, s.when) then return s.model end
  end
  return t.model
end

-- The state for every client, and one meta per interaction: true while it is
-- available (its when matches), absent otherwise. The targeting shows only those.
local function writeMeta(o, t)
  if not o.netId then return end
  pcall(lsmp.setEntityMeta, o.netId, "rlx:objState", Util.wireSafe(o.state))
  for _, a in ipairs(t.interactions) do
    pcall(lsmp.setEntityMeta, o.netId, "rlx:oa:" .. t.name .. ":" .. a.id, Objects.matches(o.state, a.when) or nil)
  end
end

local function despawn(o)
  if not o.netId then return end
  Objects.byNet[o.netId] = nil
  if lsmp.entityExists(o.netId) then pcall(lsmp.deleteEntity, o.netId) end
  o.netId, o.model = nil, nil
  Objects.live[o.id] = nil
end

local function spawn(o)
  local t = typeOf(o)
  if not t then return nil end
  local model = modelFor(t, o)
  local opts = { lifePolicy = "keep", dimension = o.dimension or 0, noOffset = t.noOffset or nil }
  if o.rotation then opts.rotation = o.rotation else opts.heading = o.heading or 0.0 end
  local ok, netId, err = pcall(lsmp.createEntity, "object", model, o.coords, opts)
  if not ok or not netId then
    if not o.warned then
      o.warned = true
      lsmp.warn(("[RLX] object %s (%s) not created: %s"):format(o.id, o.type, tostring(ok and (err or lsmp.getLastError()) or netId)))
    end
    return nil
  end
  o.warned = nil
  local frozen = t.frozen ~= false
  if frozen and Util.api("setEntityFrozen") then pcall(lsmp.setEntityFrozen, netId, true) end
  if o.rotation then
    if Util.api("setEntityRotation") then pcall(lsmp.setEntityRotation, netId, o.rotation) end
  elseif Util.api("setEntityHeading") then
    pcall(lsmp.setEntityHeading, netId, o.heading or 0.0)
  end
  local r = o.rotation or { x = 0.0, y = 0.0, z = o.heading or 0.0 }
  -- Frozen and unbreakable on every client, like a prop (client/place.lua).
  pcall(lsmp.setEntityMeta, netId, "rlx:propFlags", { frozen = frozen, breakable = t.breakable == true, rot = { x = r.x + 0.0, y = r.y + 0.0, z = r.z + 0.0 } })
  pcall(lsmp.setEntityMeta, netId, "rlx:obj", o.id)
  pcall(lsmp.setEntityMeta, netId, "rlx:objType", o.type)
  o.netId, o.model, o.spawnedAt = netId, model, now()
  Objects.byNet[netId] = o.id
  Objects.live[o.id] = o
  writeMeta(o, t)
  return netId
end

---------------------------------------------------------------------------
-- Kinds of objects
---------------------------------------------------------------------------

local function access(v)
  if type(v) == "string" then return v end
  if type(v) == "table" then return Util.deepCopy(v) end
  return nil
end

-- def: see the top of this file. Functions are kept by the library of the
-- resource; what arrives here is plain data.
function Objects.define(name, def, resource)
  if not enabled() then return false, "module_disabled:objects" end
  if not validName(name) then return false, "invalid object type name (letters, digits, _ and -)" end
  if type(def) ~= "table" then return false, "object definition expected" end
  local old = Objects.types[name]
  if old and old.resource ~= resource and resource ~= "rlx" then return false, "object type of another resource: " .. old.resource end
  local model = modelOf(def.model)
  if not model then return false, "model expected" end
  if def.state ~= nil and not plain(def.state, 0) then return false, "state: plain values only (text, numbers, booleans, tables)" end
  local t = {
    name = name, resource = resource, model = model, label = def.label,
    persist = def.persist ~= false, frozen = def.frozen ~= false, breakable = def.breakable == true, noOffset = def.noOffset == true,
    state = Util.deepCopy(type(def.state) == "table" and def.state or {}),
    range = Util.clamp(Util.toNumber(def.range) or Util.toNumber(cfg().range) or 120.0, 10.0, 500.0),
    maxPerOwner = Util.toInt(def.maxPerOwner), stages = {}, interactions = {}, byAction = {},
  }
  for _, s in ipairs(type(def.stages) == "table" and def.stages or {}) do
    local m = type(s) == "table" and modelOf(s.model)
    if m then t.stages[#t.stages + 1] = { when = type(s.when) == "table" and Util.deepCopy(s.when) or nil, model = m } end
  end
  local every = type(def.every) == "table" and (Util.toNumber(def.every.seconds) or (Util.toNumber(def.every.minutes) and def.every.minutes * 60)) or nil
  if every then t.every = math.max(5, every); t.nextTick = now() + t.every * 1000 end
  for i, a in ipairs(type(def.interactions) == "table" and def.interactions or {}) do
    if type(a) == "table" then
      local id = a.id ~= nil and tostring(a.id) or ("a" .. i)
      if not validName(id, 32) then return false, "invalid interaction id: " .. id end
      local act = {
        id = id, label = a.label or id, description = a.description, icon = a.icon, distance = a.distance, order = a.order,
        job = access(a.job), gang = access(a.gang), onDuty = a.onDuty == true, item = type(a.item) == "string" and a.item or nil,
        consume = a.consume == true, ownerOnly = a.ownerOnly == true, when = type(a.when) == "table" and Util.deepCopy(a.when) or nil,
      }
      t.interactions[#t.interactions + 1] = act
      t.byAction[id] = act
    end
  end

  -- The targeting options: shown on the objects of this kind where the
  -- interaction is available (meta rlx:oa:<type>:<action>), checked again here.
  if old then
    for _, a in ipairs(old.interactions) do
      if not t.byAction[a.id] then Targets.unregister("obj:" .. name .. ":" .. a.id, old.resource) end
    end
  end
  for _, a in ipairs(t.interactions) do
    local targetId = "obj:" .. name .. ":" .. a.id
    local ok, err = Targets.register({
      id = targetId, type = "object", label = Util.tr(a.label), description = a.description and Util.tr(a.description) or nil,
      icon = a.icon, distance = a.distance, order = a.order, job = a.job, gang = a.gang, onDuty = a.onDuty, item = a.item,
      meta = { key = "rlx:oa:" .. name .. ":" .. a.id, value = true },
    }, resource)
    if not ok then return false, err end
    local key = tostring(resource) .. ":" .. targetId
    if not Objects.listening[key] then
      Objects.listening[key] = true
      lsmp.on("rlx:target:" .. key, function(src, info) Objects.interact(src, name, a.id, info, key) end)
    end
  end
  Objects.types[name] = t

  -- Objects already there (from the database, or before a reload): new model, new options.
  for _, o in pairs(Objects.list) do
    if o.type == name then
      -- Another model, or placed another way: built again.
      if o.netId and (o.model ~= modelFor(t, o) or (old and (old.noOffset ~= t.noOffset or old.frozen ~= t.frozen or old.breakable ~= t.breakable))) then despawn(o) end
      if o.netId then writeMeta(o, t) end
    end
  end
  lsmp.emit("rlx:objectTypeDefined", name, resource)
  return true
end

function Objects.undefine(name)
  local t = Objects.types[name]
  if not t then return false end
  for _, a in ipairs(t.interactions) do Targets.unregister("obj:" .. name .. ":" .. a.id, t.resource) end
  Objects.types[name] = nil
  for id, o in pairs(Objects.list) do
    if o.type == name then
      despawn(o)
      -- Objects that are not saved go with their kind; saved ones wait for it.
      if not o.persist then unindex(o); Objects.list[id] = nil end
    end
  end
  return true
end

-- The kinds of objects: { name, resource, label, count, interactions }.
function Objects.kinds(resource)
  local out = {}
  for name, t in pairs(Objects.types) do
    if resource == nil or t.resource == resource then
      local n = 0
      for _, o in pairs(Objects.list) do if o.type == name then n = n + 1 end end
      out[#out + 1] = { name = name, resource = t.resource, label = t.label and Util.tr(t.label) or name, count = n, interactions = #t.interactions }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

---------------------------------------------------------------------------
-- Objects
---------------------------------------------------------------------------

local function newId()
  Objects.auto = Objects.auto + 1
  return ("o%x%04x%03d"):format(now(), math.random(0, 0xFFFF), Objects.auto % 1000)
end

local function count(filter)
  local n = 0
  for _, o in pairs(Objects.list) do
    if (not filter.type or o.type == filter.type) and (not filter.owner or o.owner == filter.owner) then n = n + 1 end
  end
  return n
end

-- Puts an object in the world. opts: { id, heading, rotation, dimension,
-- owner (a citizenid, or any text), state (over the defaults), data (fixed),
-- persist }. Returns its id, or nil and the reason.
function Objects.spawn(typeName, coords, opts, resource)
  if not enabled() then return nil, "module_disabled:objects" end
  local t = Objects.types[typeName]
  if not t then return nil, "unknown object type: " .. tostring(typeName) end
  opts = type(opts) == "table" and opts or {}
  local pos = Util.vec(coords)
  if not pos then return nil, "invalid coords" end
  if opts.state ~= nil and (type(opts.state) ~= "table" or not plain(opts.state, 0)) then return nil, "state: plain values only" end
  if opts.data ~= nil and (type(opts.data) ~= "table" or not plain(opts.data, 0)) then return nil, "data: plain values only" end
  local owner = opts.owner ~= nil and tostring(opts.owner):sub(1, 80) or nil
  local max = Util.toInt(cfg().max) or 20000
  if count({}) >= max then return nil, "too many objects (" .. max .. ")" end
  if owner and t.maxPerOwner and count({ type = typeName, owner = owner }) >= t.maxPerOwner then return nil, E("object_too_many", t.maxPerOwner) end
  local id = opts.id ~= nil and tostring(opts.id) or newId()
  if not validName(id) then return nil, "invalid object id" end
  if Objects.list[id] then return nil, "object id taken: " .. id end
  local state = Util.deepCopy(t.state)
  for k, v in pairs(opts.state or {}) do state[k] = Util.deepCopy(v) end
  local data, why = Hooks.run("spawnObject", {
    type = typeName, id = id, coords = pos, heading = Util.toNumber(opts.heading) or Util.toNumber(Util.field(coords, "heading")) or 0.0,
    dimension = Util.toInt(opts.dimension) or 0, owner = owner, state = state, resource = resource,
  }, { "type", "id", "resource" })
  if not data then return nil, why or E("refused") end
  pos = Util.vec(data.coords) or pos
  if type(data.state) == "table" and plain(data.state, 0) then state = data.state end
  local t0 = now()
  local o = {
    id = id, type = typeName, coords = pos, heading = ((Util.toNumber(data.heading) or 0.0) % 360) + 0.0,
    rotation = opts.rotation ~= nil and Util.vec(opts.rotation) or nil, dimension = Util.toInt(data.dimension) or 0,
    owner = data.owner ~= nil and tostring(data.owner):sub(1, 80) or nil, state = state, data = Util.deepCopy(opts.data),
    persist = t.persist and opts.persist ~= false, created = t0, updated = t0,
  }
  Objects.list[id] = o
  index(o)
  markSave(o)
  setTimeout(function() lsmp.emit("rlx:objectSpawned", snapshot(o)) end, 0)
  -- A player stands there: the entity comes now rather than at the next tick.
  Objects.stream(o)
  return id
end

local function find(id)
  local o = Objects.list[tostring(id or "")]
  if not o then return nil, "unknown object: " .. tostring(id) end
  return o
end

-- Changes the state: changes = { key = value } (a key set to nil is removed),
-- or a key and its value.
function Objects.setState(id, changes, value)
  local o, err = find(id)
  if not o then return false, err end
  if type(changes) ~= "table" then
    if type(changes) ~= "string" then return false, "state key expected" end
    changes = { [changes] = value == nil and lsmp.null or value }
  end
  local applied = {}
  for k, v in pairs(changes) do
    if type(k) ~= "string" then return false, "state keys are texts" end
    if v == lsmp.null then v = nil end
    if not plain(v, 0) then return false, "state: plain values only (" .. k .. ")" end
    applied[k] = v == nil and lsmp.null or v
  end
  for k, v in pairs(applied) do o.state[k] = v ~= lsmp.null and Util.deepCopy(v) or nil end
  local size = encode(o.state)
  if size and #size > (Util.toInt(cfg().maxStateBytes) or 8192) then lsmp.warn(("[RLX] object %s: its state is %d bytes, keep it small (it goes to every player around)"):format(o.id, #size)) end
  o.updated = now()
  markSave(o)
  local t = typeOf(o)
  if t and o.netId then
    if o.model ~= modelFor(t, o) then despawn(o); Objects.stream(o) else Objects.pendingMeta[o.id] = true end
  end
  setTimeout(function() lsmp.emit("rlx:objectStateChanged", o.id, o.type, applied, Util.deepCopy(o.state)) end, 0)
  return true
end

function Objects.move(id, coords, heading, dimension)
  local o, err = find(id)
  if not o then return false, err end
  local pos = Util.vec(coords)
  if not pos then return false, "invalid coords" end
  o.coords = pos
  if heading ~= nil then o.heading = ((Util.toNumber(heading) or 0.0) % 360) + 0.0; o.rotation = nil end
  if dimension ~= nil then o.dimension = Util.toInt(dimension) or 0 end
  o.updated = now()
  index(o)
  markSave(o)
  if o.netId then despawn(o) end
  Objects.stream(o)
  return true
end

-- by: the player who removes it (hooks), or nil.
function Objects.remove(id, by)
  local o, err = find(id)
  if not o then return false, err end
  local data, why = Hooks.run("removeObject", { source = Util.toInt(by), id = o.id, type = o.type }, { "id", "type" })
  if not data then return false, why or E("refused") end
  local snap = snapshot(o)
  despawn(o)
  unindex(o)
  Objects.list[o.id] = nil
  Objects.dirty[o.id] = nil
  if o.persist then Objects.deleted[o.id] = true end
  local t = typeOf(o)
  setTimeout(function()
    lsmp.emit("rlx:objectRemoved", snap.id, snap.type, snap)
    if t then lsmp.emit("rlx:objRemove:" .. t.resource .. ":" .. t.name, snap) end
  end, 0)
  return true
end

function Objects.get(id)
  local o = Objects.list[tostring(id or "")]
  return o and snapshot(o) or nil
end

function Objects.fromEntity(netId)
  local id = Objects.byNet[Util.toInt(netId) or -1]
  return id and Objects.get(id) or nil
end

-- filter: { type, owner, dimension, coords, radius (10 by default with coords), limit }.
function Objects.find(filter)
  filter = type(filter) == "table" and filter or {}
  local c = filter.coords and Util.vec(filter.coords)
  local radius = Util.toNumber(filter.radius) or 10.0
  local limit = Util.clamp(Util.toInt(filter.limit) or 200, 1, 5000)
  local out = {}
  local dim = Util.toInt(filter.dimension)
  for _, o in pairs(Objects.list) do
    if (not filter.type or o.type == filter.type) and (filter.owner == nil or o.owner == tostring(filter.owner))
      and (dim == nil or (o.dimension or 0) == dim) then
      local d = c and Util.distance(o.coords, c) or 0
      if d <= radius or not c then out[#out + 1] = { o = o, d = d } end
    end
  end
  table.sort(out, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.o.id < b.o.id end)
  local list = {}
  for i = 1, math.min(#out, limit) do list[i] = snapshot(out[i].o) end
  return list
end

---------------------------------------------------------------------------
-- Interactions (targeting, checked again here)
---------------------------------------------------------------------------

local function tell(src, text, kind) lsmp.emitClient(src, "rlx:notify", text, kind or "error", 5000) end

function Objects.interact(src, typeName, actionId, info, key)
  local P = Players[src]
  local t = Objects.types[typeName]
  local a = t and t.byAction[actionId]
  local netId = type(info) == "table" and Util.toInt(info.netId) or nil
  local id = netId and Objects.byNet[netId]
  local o = id and Objects.list[id]
  if not P or not a or not o or o.type ~= typeName then return false end
  if not Objects.matches(o.state, a.when) then tell(src, L("object_unavailable")); return false end
  if a.ownerOnly and o.owner ~= P.citizenid then tell(src, L("object_not_owner")); return false end
  local data, why = Hooks.run("interactObject", { source = src, id = o.id, type = typeName, action = actionId }, { "id", "type", "action" })
  if not data then tell(src, why or L("refused")); return false end
  if a.consume and a.item then
    local ok = P:removeItem(a.item, 1)
    if not ok then tell(src, L("object_unavailable")); return false end
  end
  lsmp.emit("rlx:objAction:" .. t.resource .. ":" .. typeName .. ":" .. actionId, src, snapshot(o))
  lsmp.emit("rlx:objectUsed", src, o.id, typeName, actionId)
  return true
end

---------------------------------------------------------------------------
-- Streaming: entities only near the players
---------------------------------------------------------------------------

local function playerSpots()
  local out = {}
  for _, src in ipairs(lsmp.getPlayers()) do
    local ped = lsmp.getPlayerPed(src)
    local okC, c = pcall(lsmp.getEntityCoords, ped)
    local pos = okC and Util.vec(c) or nil
    if pos then
      local okD, dim = pcall(lsmp.getPlayerDimension, src)
      out[#out + 1] = { pos = pos, dim = okD and Util.toInt(dim) or 0 }
    end
  end
  return out
end

local function maxRange()
  local r = 0
  for _, t in pairs(Objects.types) do if t.range > r then r = t.range end end
  return r
end

-- One object, right now (after it is spawned or moved).
function Objects.stream(o, spots)
  local t = typeOf(o)
  if not t then return end
  for _, s in ipairs(spots or playerSpots()) do
    if s.dim == (o.dimension or 0) and Util.distance(s.pos, o.coords) <= t.range then
      if not o.netId then spawn(o) end
      return
    end
  end
end

function Objects.streamTick()
  local spots = playerSpots()
  local wanted, keep = {}, {}
  local r = maxRange()
  if r > 0 then
    for _, s in ipairs(spots) do
      local x0, x1 = math.floor((s.pos.x - r) / CELL), math.floor((s.pos.x + r) / CELL)
      local y0, y1 = math.floor((s.pos.y - r) / CELL), math.floor((s.pos.y + r) / CELL)
      for cx = x0, x1 do
        for cy = y0, y1 do
          local cell = Objects.cells[s.dim .. ":" .. cx .. ":" .. cy]
          if cell then
            for id in pairs(cell) do
              local o = Objects.list[id]
              local t = o and typeOf(o)
              if t then
                local d = Util.distance(s.pos, o.coords)
                if d <= t.range then wanted[id] = o elseif d <= t.range * 1.3 then keep[id] = true end
              end
            end
          end
        end
      end
    end
  end
  -- An entity deleted by something else: it is built again.
  for id, o in pairs(Objects.live) do
    if o.netId and not lsmp.entityExists(o.netId) then Objects.byNet[o.netId] = nil; o.netId = nil; Objects.live[id] = nil end
  end
  local budget = Util.toInt(cfg().spawnPerTick) or 40
  for id, o in pairs(wanted) do
    if not o.netId and budget > 0 then spawn(o); budget = budget - 1 end
  end
  for id, o in pairs(Objects.live) do
    if not wanted[id] and not keep[id] then despawn(o) end
  end
  Objects.ticks = Objects.ticks + 1
  if Objects.ticks % 10 == 0 then Objects.checkModels() end
end

-- Some game models are never built in the players' games when the server
-- creates them (prop_hobo_stove_01, prop_plant_01a...). Every 10 s each player
-- is asked which objects around them (placed more than 6 s ago) their game
-- did not build: such a model is reported once, and in rlx doctor.
function Objects.checkModels()
  local t0 = now()
  for _, src in ipairs(lsmp.getPlayers()) do
    local okC, c = pcall(lsmp.getEntityCoords, lsmp.getPlayerPed(src))
    local pos = okC and Util.vec(c)
    local okD, dim = pcall(lsmp.getPlayerDimension, src)
    if pos then
      local list = {}
      for _, o in pairs(Objects.live) do
        if o.netId and (o.dimension or 0) == (okD and Util.toInt(dim) or 0) and t0 - (o.spawnedAt or t0) > 6000
          and not Objects.badModels[o.type .. ":" .. tostring(o.model)] and Util.distance(pos, o.coords) <= 40.0 then
          list[#list + 1] = o.netId
          if #list >= 30 then break end
        end
      end
      if #list > 0 then lsmp.emitClient(src, "rlx:objCheck", list) end
    end
  end
end

lsmp.onClient("rlx:objMissing", function(src, list)
  if type(list) ~= "table" then return end
  for i, netId in ipairs(list) do
    if i > 30 then break end
    local id = Objects.byNet[Util.toInt(netId) or -1]
    local o = id and Objects.list[id]
    if o and o.model then
      local key = o.type .. ":" .. tostring(o.model)
      if not Objects.badModels[key] then
        Objects.badModels[key] = { type = o.type, model = o.model }
        lsmp.warn(("[RLX] object kind %s: its model %s does not show in the players' games (some game models cannot be created by the server): pick another model"):format(o.type, tostring(o.model)))
      end
    end
  end
end)

-- State written to the entities, at most ten times a second per object.
function Objects.flushMeta()
  local ids = Objects.pendingMeta
  Objects.pendingMeta = {}
  for id in pairs(ids) do
    local o = Objects.list[id]
    local t = o and typeOf(o)
    if t and o.netId then writeMeta(o, t) end
  end
end

-- The ticks of each kind (every = { seconds | minutes }): one event per kind
-- with every object of it, in batches.
function Objects.tick()
  local t0 = now()
  for name, t in pairs(Objects.types) do
    if t.every and t0 >= (t.nextTick or 0) then
      t.nextTick = t0 + t.every * 1000
      local batch = {}
      for _, o in pairs(Objects.list) do
        if o.type == name then
          batch[#batch + 1] = snapshot(o)
          if #batch >= 200 then lsmp.emit("rlx:objTick:" .. t.resource .. ":" .. name, batch); batch = {} end
        end
      end
      if #batch > 0 then lsmp.emit("rlx:objTick:" .. t.resource .. ":" .. name, batch) end
    end
  end
end

---------------------------------------------------------------------------
-- Start, stop
---------------------------------------------------------------------------

function Objects.init()
  if not enabled() then return end
  local rows = DB.run("object_all", {}) or {}
  local n = 0
  for _, row in ipairs(rows) do
    local id = tostring(row.id)
    if not Objects.list[id] then
      local rot = decode(row.rotation)
      local o = {
        id = id, type = row.type, coords = { x = tonumber(row.x) + 0.0, y = tonumber(row.y) + 0.0, z = tonumber(row.z) + 0.0 },
        heading = (tonumber(row.heading) or 0.0) + 0.0, rotation = rot and Util.vec(rot) or nil, dimension = Util.toInt(row.dimension) or 0,
        owner = (row.owner ~= nil and row.owner ~= lsmp.null and row.owner ~= "") and tostring(row.owner) or nil,
        state = decode(row.state) or {}, data = decode(row.data), persist = true,
        created = tonumber(row.created) or now(), updated = tonumber(row.updated) or now(),
      }
      Objects.list[id] = o
      index(o)
      n = n + 1
    end
  end
  if n > 0 then lsmp.log("[RLX] objects: " .. n .. " loaded") end
  setInterval(function() Objects.flushMeta() end, 100)
  setInterval(function() lsmp.createThread(function() Objects.streamTick(); Objects.tick() end) end, 1000)
  setInterval(function() if next(Objects.dirty) or next(Objects.deleted) then lsmp.createThread(Objects.flush) end end,
    math.max(1, Util.toInt(cfg().saveSeconds) or 5) * 1000)
end

-- A resource stops: its kinds of objects go (their saved objects wait for it).
function Objects.unregisterResource(resource)
  for name, t in pairs(Objects.types) do
    if t.resource == resource then Objects.undefine(name) end
  end
end

lsmp.on("resourceStop", function(name)
  if name == lsmp.getResourceName() then
    for _, o in pairs(Objects.list) do despawn(o) end
    if DB.ready then Objects.flush() end
  end
end)
