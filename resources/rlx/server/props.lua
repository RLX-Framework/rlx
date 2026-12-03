-- RLX (server): props, objects placed in the world for every player.
--
-- A prop is a networked object created by the server, frozen and kept
-- (lifePolicy "keep"): it never falls, never despawns, and RLX puts it back
-- if something deletes it. Furniture, barriers, a market stall, a drug lab,
-- map additions without an MLO. Its netId works with the rest of RLX
-- (RLX.AddTarget on its model, states, decals on it).
--
--   RLX.AddProp({ model = "prop_barrier_work05", coords = { x, y, z }, heading = 90 })
--   RLX.AddProp({ id = "stall_1", model = "prop_gazebo_02", coords = c, rotation = { x = 0, y = 0, z = 45 },
--                 frozen = true, breakable = false, dimension = 0, data = { owner = "cid" } })
--
-- coords: the base of the model (like CREATE_OBJECT); noOffset = true: its
-- origin. The props of a resource go away with it. persist = true: saved,
-- back after a restart of the server (and kept when its resource stops).
-- On the entity: the state "rlx:prop" = the prop id (RLX.GetEntityState).

Props = { list = {}, auto = 0, byNet = {} }

-- Props kept across restarts (persist = true), in the storage of rlx.
local function stored() local ok, v = pcall(lsmp.storage.get, "persistProps"); return ok and type(v) == "table" and v or {} end
local function keep(p)
  local all = stored()
  all[p.id] = { model = p.model, coords = p.coords, heading = p.heading, rotation = p.rotation or false, frozen = p.frozen ~= false,
    breakable = p.breakable == true, noOffset = p.noOffset == true, dimension = p.dimension or 0, data = p.data or false, owner = p.owner }
  pcall(lsmp.storage.set, "persistProps", all)
end
local function forget(id)
  local all = stored()
  if all[id] == nil then return end
  all[id] = nil
  pcall(lsmp.storage.set, "persistProps", all)
end

local MAX_PROPS = 2000

local function look(def, into)
  into = into or {}
  if def.coords ~= nil then into.coords = Util.vec(def.coords) end
  if def.heading ~= nil then into.heading = ((Util.toNumber(def.heading) or 0) % 360) + 0.0 end
  if def.rotation ~= nil then into.rotation = Util.vec(def.rotation) end
  if def.frozen ~= nil then into.frozen = def.frozen ~= false end
  if def.breakable ~= nil then into.breakable = def.breakable == true end
  if def.noOffset ~= nil then into.noOffset = def.noOffset == true end
  if def.dimension ~= nil then into.dimension = Util.toInt(def.dimension) end
  if def.data ~= nil then into.data = Util.deepCopy(def.data) end
  return into
end

local function model(m)
  if type(m) == "string" and m ~= "" and #m <= 64 then return m end
  local n = Util.toInt(m)
  if n and n ~= 0 then return n end
  return nil
end

local function call(name, ...)
  local f = Util.api(name)
  if not f then return false end
  local ok, r = pcall(f, ...)
  return ok and r
end

-- Creates (or re-creates) the entity of a prop. Returns the netId or nil, err.
-- What each client applies to the prop's object: frozen, unbreakable, its turn.
function Props.flags(p)
  local r = p.rotation or { x = 0.0, y = 0.0, z = p.heading or 0.0 }
  return { frozen = p.frozen ~= false, breakable = p.breakable == true, rot = { x = r.x + 0.0, y = r.y + 0.0, z = r.z + 0.0 } }
end

local function spawn(p)
  local opts = { lifePolicy = "keep", dimension = p.dimension or 0, noOffset = p.noOffset or nil }
  if p.rotation then opts.rotation = p.rotation else opts.heading = p.heading or 0.0 end
  local ok, netId, err = pcall(lsmp.createEntity, "object", p.model, p.coords, opts)
  if not ok or not netId then return nil, tostring(ok and (err or lsmp.getLastError()) or netId) end
  if p.frozen ~= false then call("setEntityFrozen", netId, true) end
  -- The turn is set again after the creation (the game may keep the model's own).
  if p.rotation then call("setEntityRotation", netId, p.rotation) else call("setEntityHeading", netId, p.heading or 0.0) end
  pcall(lsmp.setEntityMeta, netId, "rlx:prop", p.id)
  -- Each client freezes it, makes it unbreakable and turns it on its side (client/place.lua).
  pcall(lsmp.setEntityMeta, netId, "rlx:propFlags", Props.flags(p))
  p.netId = netId
  Props.byNet[netId] = p.id
  return netId
end

local function despawn(p)
  if p.netId then
    Props.byNet[p.netId] = nil
    if lsmp.entityExists(p.netId) then pcall(lsmp.deleteEntity, p.netId) end
    p.netId = nil
  end
end

-- def: see the top of this file. Returns the prop id and its netId, or nil
-- and the reason.
function Props.add(def, owner)
  if type(def) ~= "table" then return nil, "prop definition expected" end
  local m = model(def.model)
  if not m then return nil, "model expected" end
  local id = def.id ~= nil and tostring(def.id) or nil
  if not id then Props.auto = Props.auto + 1; id = tostring(owner) .. "_prop" .. Props.auto end
  local p = look(def, { id = id, owner = owner, model = m, frozen = def.frozen ~= false })
  if not p.coords then return nil, "coords expected" end
  local old = Props.list[id]
  if old and owner and old.owner ~= owner and owner ~= "rlx" then return nil, "prop of another resource" end
  if not old then
    local n = 0
    for _ in pairs(Props.list) do n = n + 1 end
    if n >= MAX_PROPS then return nil, "too many props (" .. MAX_PROPS .. ")" end
  else
    despawn(old)
  end
  local netId, err = spawn(p)
  if not netId then return nil, "prop not created: " .. id .. ": " .. tostring(err) end
  Props.list[id] = p
  if def.persist == true then p.persist = true; keep(p) elseif old and old.persist then forget(id) end
  lsmp.emit("rlx:propAdded", id, Util.deepCopy(p))
  return id, netId
end

-- Move it, turn it, freeze it...: only the options given change (not the model).
function Props.update(id, changes, owner)
  local p = Props.list[tostring(id)]
  if not p then return false, "unknown prop" end
  if owner and p.owner ~= owner and owner ~= "rlx" then return false, "prop of another resource" end
  if type(changes) ~= "table" then return false, "changes expected" end
  local dim = p.dimension
  look(changes, p)
  if changes.rotation == nil and changes.heading ~= nil then p.rotation = nil end
  if not p.netId or not lsmp.entityExists(p.netId) or p.dimension ~= dim or changes.noOffset ~= nil then
    despawn(p)
    if p.persist then keep(p) end
    return spawn(p) ~= nil
  end
  if p.persist then keep(p) end
  if changes.coords ~= nil then call("setEntityCoords", p.netId, p.coords, { noOffset = p.noOffset == true }) end
  if p.rotation and (changes.rotation ~= nil) then call("setEntityRotation", p.netId, p.rotation)
  elseif changes.heading ~= nil then call("setEntityHeading", p.netId, p.heading) end
  if changes.frozen ~= nil then call("setEntityFrozen", p.netId, p.frozen ~= false) end
  if changes.frozen ~= nil or changes.breakable ~= nil or changes.rotation ~= nil or changes.heading ~= nil then
    pcall(lsmp.setEntityMeta, p.netId, "rlx:propFlags", Props.flags(p))
  end
  return true
end

function Props.remove(id, owner)
  id = tostring(id)
  local p = Props.list[id]
  if not p then return false end
  if owner and p.owner ~= owner and owner ~= "rlx" then return false, "prop of another resource" end
  Props.list[id] = nil
  despawn(p)
  if p.persist then forget(id) end
  lsmp.emit("rlx:propRemoved", id)
  return true
end

function Props.get(id)
  local p = Props.list[tostring(id)]
  return p and Util.deepCopy(p) or nil
end

-- The prop of an entity (its id), or nil.
function Props.fromEntity(netId) return Props.byNet[Util.toInt(netId) or -1] end

function Props.all(owner)
  local out = {}
  for _, p in pairs(Props.list) do
    if owner == nil or p.owner == owner then out[#out + 1] = Util.deepCopy(p) end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- The props around a position (ids, closest first).
function Props.near(coords, radius, dimension)
  local c = Util.vec(coords)
  if not c then return {} end
  radius = Util.toNumber(radius) or 5.0
  local out = {}
  for id, p in pairs(Props.list) do
    if dimension == nil or (p.dimension or 0) == dimension then
      local d = Util.distance(p.coords, c)
      if d <= radius then out[#out + 1] = { id = id, distance = d } end
    end
  end
  table.sort(out, function(a, b) return a.distance < b.distance end)
  local ids = {}
  for i, e in ipairs(out) do ids[i] = e.id end
  return ids
end

lsmp.on("resourceStop", function(name)
  if name == "rlx" then
    for _, p in pairs(Props.list) do despawn(p) end
    return
  end
  for id, p in pairs(Props.list) do
    if p.owner == name then
      if p.persist then Props.list[id] = nil; despawn(p) else Props.remove(id) end
    end
  end
end)

-- The persistent props come back when the server (or rlx) starts.
lsmp.createThread(function()
  if not Modules.on("props") then return end
  for id, d in pairs(stored()) do
    if type(d) == "table" and not Props.list[id] then
      local def = { id = id, model = d.model, coords = d.coords, heading = d.heading, rotation = d.rotation or nil, frozen = d.frozen,
        breakable = d.breakable, noOffset = d.noOffset, dimension = d.dimension, data = d.data or nil, persist = true }
      local ok, err = Props.add(def, d.owner or "rlx")
      if not ok then lsmp.warn("[RLX] persistent prop " .. id .. ": " .. tostring(err)) end
    end
  end
end)

-- Deleted by something else (an admin tool, a crash of its owner): back.
function Props.restore()
  local n = 0
  for _, p in pairs(Props.list) do
    if not p.netId or not lsmp.entityExists(p.netId) then
      if p.netId then Props.byNet[p.netId] = nil; p.netId = nil end
      spawn(p)
      n = n + 1
    end
  end
  return n
end

lsmp.createThread(function()
  while true do
    lsmp.wait(10000)
    if Modules.on("props") then Props.restore() end
  end
end)

-- A player was just resurrected (that clears the area around them): the
-- RLX props and NPCs come back now rather than in 10 to 15 s.
local lastRestore = {}
lsmp.onClient("rlx:resurrected", function(source)
  local now = lsmp.nowMs()
  if lastRestore[source] and now - lastRestore[source] < 3000 then return end
  lastRestore[source] = now
  lsmp.wait(800)
  Props.restore()
  if Peds and Peds.restore then Peds.restore() end
  pcall(lsmp.emit, "rlx:playerResurrected", source)
end)
lsmp.on("playerLeave", function(src) lastRestore[src] = nil end)

-- Config.TracePlacement: the steps of a player's placement mode, in the
-- console (diagnostics). Limited to 40 lines per player and per minute.
local traced = {}
lsmp.onClient("rlx:placeTrace", function(source, step)
  if not Config.TracePlacement then return end
  local now, t = lsmp.nowMs(), traced[source]
  if not t or now - t.since > 60000 then t = { since = now, n = 0 }; traced[source] = t end
  t.n = t.n + 1
  if t.n > 40 then return end
  lsmp.log(("[RLX] placement #%s: %s"):format(tostring(source), tostring(step):sub(1, 80)))
end)