-- RLX: owned vehicles (vehicles module), table rlx_vehicles.
--
-- A vehicle has a unique plate, an owner (citizenid), a model,
-- its properties ("props": colors, parts, extras, state... see
-- client/game.lua), a garage and a stored / out state.
-- Out in the world, the entity carries the "rlx:plate" and "rlx:props" meta:
-- each client applies its properties when it sees it.
-- All these functions wait for the database (handler or lsmp.createThread).

Vehicles = { spawned = {} } -- spawned[plate] = netId

local function enabled() return Modules.on("vehicles") end

local COLUMNS = "id, plate, citizenid, model, props, garage, stored, created"

DB.SQL.veh_insert = "INSERT INTO rlx_vehicles (plate, citizenid, model, props, garage, stored, created) VALUES (?, ?, ?, ?, ?, ?, ?)"
DB.SQL.veh_get = "SELECT " .. COLUMNS .. " FROM rlx_vehicles WHERE plate = ?"
DB.SQL.veh_by_owner = "SELECT " .. COLUMNS .. " FROM rlx_vehicles WHERE citizenid = ? ORDER BY id"
DB.SQL.veh_set_props = "UPDATE rlx_vehicles SET props = ? WHERE plate = ?"
DB.SQL.veh_set_garage = "UPDATE rlx_vehicles SET garage = ?, stored = ? WHERE plate = ?"
DB.SQL.veh_set_owner = "UPDATE rlx_vehicles SET citizenid = ? WHERE plate = ?"
DB.SQL.veh_delete = "DELETE FROM rlx_vehicles WHERE plate = ?"
DB.SQL.veh_plate_taken = "SELECT id FROM rlx_vehicles WHERE plate = ?"
DB.SQL.veh_all_stored = "UPDATE rlx_vehicles SET stored = 1 WHERE stored = 0"
-- Persistent vehicles: where a vehicle out was left (JSON { x, y, z, h, d, locked }).
DB.SQL.veh_set_location = "UPDATE rlx_vehicles SET location = ? WHERE plate = ?"
DB.SQL.veh_out = "SELECT " .. COLUMNS .. ", location FROM rlx_vehicles WHERE stored = 0"
DB.SQL.veh_out_unplaced = "UPDATE rlx_vehicles SET stored = 1 WHERE stored = 0 AND location = ''"
DB.MIGRATIONS[#DB.MIGRATIONS + 1] = "ALTER TABLE rlx_vehicles ADD COLUMN location VARCHAR(255) NOT NULL DEFAULT ''"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_vehicles (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    plate VARCHAR(8) NOT NULL,
    citizenid VARCHAR(16) NOT NULL,
    model VARCHAR(64) NOT NULL,
    props MEDIUMTEXT NOT NULL,
    garage VARCHAR(64) NOT NULL DEFAULT '',
    stored TINYINT NOT NULL DEFAULT 1,
    created BIGINT NOT NULL,
    UNIQUE KEY by_plate (plate),
    KEY by_owner (citizenid)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

local LETTERS, DIGITS = "ABCDEFGHJKLMNPRSTUVWXYZ", "0123456789"

local function cleanPlate(p)
  if type(p) ~= "string" then return nil end
  p = Util.trim(p):upper()
  if #p < 1 or #p > 8 or not p:match("^[A-Z0-9 ]+$") then return nil end
  return p
end
Vehicles.cleanPlate = cleanPlate

local function row(r)
  if not r then return nil end
  return {
    id = r.id, plate = r.plate, owner = r.citizenid, citizenid = r.citizenid, model = r.model,
    props = DB.decode(r.props, {}), garage = r.garage, stored = r.stored == 1 or r.stored == true,
    created = r.created, netId = Vehicles.spawned[r.plate],
  }
end

function Vehicles.generatePlate()
  local fmt = Config.Vehicles.plateFormat
  for _ = 1, 30 do
    local bytes = lsmp.randomBytes(#fmt)
    local out = {}
    for i = 1, #fmt do
      local c, b = fmt:sub(i, i), bytes:byte(i)
      if c == "L" then local k = b % #LETTERS + 1; out[i] = LETTERS:sub(k, k)
      elseif c == "N" then local k = b % #DIGITS + 1; out[i] = DIGITS:sub(k, k)
      else out[i] = c end
    end
    local plate = cleanPlate(table.concat(out))
    if plate then
      local taken = DB.run("veh_plate_taken", { plate })
      if taken and #taken == 0 then return plate end
    end
  end
  return nil
end

-- A vehicle for a character. opts = { plate, props, garage, stored }.
function Vehicles.add(citizenid, model, opts)
  local v, err = Vehicles.prepare(citizenid, model, opts)
  if not v then return nil, err end
  -- With everything that changed until now: the price paid just before goes with it.
  local ok, why = Store.commit({ { q = "veh_insert", p = v.params, min = 1 } })
  if not ok then return nil, why end
  lsmp.emit("rlx:vehicleAdded", v.plate, v.citizenid, v.model)
  return v.plate
end

-- Checks, plate and hook of a new vehicle; nothing is written.
function Vehicles.prepare(citizenid, model, opts)
  if not enabled() then return nil, "vehicles module disabled" end
  opts = type(opts) == "table" and opts or {}
  if type(citizenid) ~= "string" or citizenid == "" then return nil, "invalid owner" end
  if type(model) ~= "string" or not model:match("^[%w_]+$") then return nil, "invalid model" end
  local plate = opts.plate and cleanPlate(opts.plate) or Vehicles.generatePlate()
  if not plate then return nil, "invalid plate" end
  if opts.plate then
    local taken = DB.run("veh_plate_taken", { plate })
    if taken and #taken > 0 then return nil, "plate already taken" end
  end
  local props = type(opts.props) == "table" and opts.props or {}
  props.plate = plate
  local data, why = Hooks.run("addVehicle", { citizenid = citizenid, model = model:lower(), plate = plate, garage = opts.garage or Config.Vehicles.defaultGarage })
  if not data then return nil, why or E("refused") end
  return {
    plate = plate, citizenid = citizenid, model = model:lower(),
    params = { plate, citizenid, model:lower(), DB.encode(props), tostring(data.garage or ""), opts.stored == false and 0 or 1, lsmp.nowMs() },
  }
end

function Vehicles.get(plate)
  plate = cleanPlate(plate)
  if not plate then return nil end
  local rows = DB.run("veh_get", { plate })
  return rows and row(rows[1]) or nil
end

function Vehicles.getByOwner(citizenid)
  local rows, err = DB.run("veh_by_owner", { tostring(citizenid) })
  if not rows then return nil, err end
  local out = {}
  for i, r in ipairs(rows) do out[i] = row(r) end
  return out
end

function Vehicles.setProps(plate, props)
  plate = cleanPlate(plate)
  if not plate or type(props) ~= "table" then return false, "invalid parameters" end
  props.plate = plate
  local res, err = DB.run("veh_set_props", { DB.encode(props), plate })
  if not res then return false, err end
  local netId = Vehicles.spawned[plate]
  if netId and lsmp.entityExists(netId) then pcall(lsmp.setEntityMeta, netId, "rlx:props", (Vehicles.splitProps(props))) end
  return res.affectedRows > 0
end

function Vehicles.setGarage(plate, garage, stored)
  plate = cleanPlate(plate)
  if not plate then return false, "invalid plate" end
  local res, err = DB.run("veh_set_garage", { tostring(garage or ""), stored == false and 0 or 1, plate })
  if not res then return false, err end
  return res.affectedRows > 0
end

function Vehicles.setOwner(plate, citizenid)
  plate = cleanPlate(plate)
  if not plate or type(citizenid) ~= "string" then return false, "invalid parameters" end
  local current = Vehicles.get(plate)
  local hooked, why = Hooks.run("setVehicleOwner", { plate = plate, citizenid = citizenid, oldOwner = current and current.owner or nil }, { "plate", "citizenid", "oldOwner" })
  if not hooked then return false, why or E("refused") end
  local res, err = DB.run("veh_set_owner", { citizenid, plate })
  if not res then return false, err end
  if res.affectedRows > 0 then lsmp.emit("rlx:vehicleOwnerChanged", plate, citizenid) end
  return res.affectedRows > 0
end

function Vehicles.remove(plate)
  plate = cleanPlate(plate)
  if not plate then return false, "invalid plate" end
  local hooked, why = Hooks.run("removeVehicle", { plate = plate }, { "plate" })
  if not hooked then return false, why or E("refused") end
  Vehicles.despawn(plate)
  local res, err = DB.run("veh_delete", { plate })
  if not res then return false, err end
  if res.affectedRows > 0 then lsmp.emit("rlx:vehicleRemoved", plate) end
  return res.affectedRows > 0
end

-- The damage of a vehicle (health, broken windows / doors / tyres, fallen
-- bumpers, dents) is kept apart from its looks: meta "rlx:damage", kept up to
-- date by the game that simulates the vehicle and put back by every game that
-- sees it (client/game.lua). Putting it back is harmless when it is already there.
Vehicles.DAMAGE_KEYS = { engineHealth = true, bodyHealth = true, tankHealth = true, windows = true, doors = true, tyres = true, bumpers = true, deformation = true }
function Vehicles.splitProps(props)
  if type(props) ~= "table" then return nil, nil end
  local looks, damage = {}, nil
  for k, v in pairs(props) do
    if Vehicles.DAMAGE_KEYS[k] then damage = damage or {}; damage[k] = v else looks[k] = v end
  end
  return looks, damage
end

-- A vehicle entity (owned or not) with its properties.
-- opts = { heading, dimension, owner (source that simulates it first), props, warp (puts owner at the wheel), plate }
function Vehicles.create(model, coords, opts)
  opts = type(opts) == "table" and opts or {}
  if type(model) ~= "string" and type(model) ~= "number" then return nil, "invalid model" end
  local pos = Util.vec(coords)
  if not pos then return nil, "invalid position" end
  local owner = Util.toInt(opts.owner)
  local netId, err = lsmp.createEntity("vehicle", model, pos, {
    heading = (Util.toNumber(opts.heading) or Util.toNumber(Util.field(coords, "heading")) or 0) + 0.0,
    owner = owner and lsmp.playerExists(owner) and owner or nil,
    dimension = Util.toInt(opts.dimension) or (owner and lsmp.getPlayerDimension(owner)) or 0,
    lifePolicy = opts.keep == false and "whileRelevant" or "keep",
  })
  if not netId then return nil, err or lsmp.getLastError() end
  -- A netId is reused after a deletion: clear what an old
  -- vehicle may have left.
  pcall(lsmp.setEntityMeta, netId, "rlx:plate", nil)
  pcall(lsmp.setEntityMeta, netId, "rlx:props", nil)
  pcall(lsmp.setEntityMeta, netId, "rlx:damage", nil)
  pcall(lsmp.setEntityMeta, netId, "rlx:restore", nil)
  if opts.plate then lsmp.setEntityMeta(netId, "rlx:plate", opts.plate) end
  if type(opts.props) == "table" then
    local looks, damage = Vehicles.splitProps(opts.props)
    local ok = pcall(lsmp.setEntityMeta, netId, "rlx:props", looks)
    if not ok then lsmp.warn("[RLX] properties too large for vehicle " .. tostring(opts.plate)) end
    if damage then pcall(lsmp.setEntityMeta, netId, "rlx:damage", damage) end
  end
  if opts.warp and owner then lsmp.emitClient(owner, "rlx:enterVehicle", netId) end
  return netId
end

-- Spawn an owned vehicle.
function Vehicles.spawn(plate, coords, opts)
  if not enabled() then return nil, "vehicles module disabled" end
  opts = type(opts) == "table" and opts or {}
  local v = Vehicles.get(plate)
  if not v then return nil, "vehicle not found" end
  local current = Vehicles.spawned[v.plate]
  if current and lsmp.entityExists(current) then return nil, "already spawned" end
  local data, why = Hooks.run("spawnVehicle", { plate = v.plate, citizenid = v.owner, model = v.model, coords = coords, source = opts.owner })
  if not data then return nil, why or E("refused") end
  local netId, err = Vehicles.create(v.model, data.coords or coords, {
    heading = opts.heading, dimension = opts.dimension, owner = opts.owner, warp = opts.warp,
    props = v.props, plate = v.plate,
  })
  if not netId then return nil, err end
  Vehicles.spawned[v.plate] = netId
  Vehicles.setGarage(v.plate, v.garage, false)
  if Config.Vehicles.persistent ~= false then
    local c = Util.vec(data.coords or coords)
    Vehicles.places[v.plate] = nil
    if c then
      local place = { x = c.x, y = c.y, z = c.z, h = (Util.toNumber(opts.heading) or Util.toNumber(Util.field(coords, "heading")) or 0) + 0.0, d = Util.toInt(opts.dimension) or 0 }
      Vehicles.places[v.plate] = place
      DB.run("veh_set_location", { DB.encode(place), v.plate })
    end
    pcall(lsmp.storage.set, "vehSpawned", Vehicles.spawned)
  end
  lsmp.emit("rlx:vehicleSpawned", v.plate, netId, v.owner)
  return netId
end

-- Store: the entity disappears. props (optional): the latest properties.
function Vehicles.despawn(plate, props, garage)
  plate = cleanPlate(plate)
  if not plate then return false end
  local netId = Vehicles.spawned[plate]
  -- Its damage goes into the garage with it: what the client read, cleaned,
  -- completed by the last damage known (meta "rlx:damage").
  if type(props) == "table" then
    local okD, known = false, nil
    if netId and lsmp.entityExists(netId) then okD, known = pcall(lsmp.getEntityMeta, netId, "rlx:damage") end
    local merged = {}
    if okD and type(known) == "table" then for k, v in pairs(known) do merged[k] = v end end
    for k in pairs(Vehicles.DAMAGE_KEYS) do if props[k] ~= nil then merged[k] = props[k] end end
    local clean = Vehicles.cleanDamage(merged)
    for k in pairs(Vehicles.DAMAGE_KEYS) do props[k] = clean[k] end
  end
  Vehicles.spawned[plate] = nil
  if Vehicles.places then Vehicles.places[plate] = nil end
  if Vehicles.damage then Vehicles.damage[plate] = nil end
  if Config.Vehicles.persistent ~= false then
    DB.run("veh_set_location", { "", plate })
    pcall(lsmp.storage.set, "vehSpawned", Vehicles.spawned)
  end
  if netId and lsmp.entityExists(netId) then lsmp.deleteEntity(netId) end
  if type(props) == "table" then Vehicles.setProps(plate, props) end
  if garage ~= nil then Vehicles.setGarage(plate, garage, true) else
    local v = Vehicles.get(plate)
    if v then Vehicles.setGarage(plate, v.garage, true) end
  end
  lsmp.emit("rlx:vehicleStored", plate)
  return true
end

-- The plate of an entity spawned by RLX (or nil).
function Vehicles.plateOf(netId)
  return lsmp.getEntityMeta(Util.toInt(netId) or -1, "rlx:plate")
end

function Player:getVehicles()
  return Vehicles.getByOwner(self.citizenid)
end

---------------------------------------------------------------------------
-- Persistent vehicles (Config.Vehicles.persistent)
---------------------------------------------------------------------------
-- Every vehicle out is followed: its place, its damage (read by the server
-- from the sync data), its lock. If its entity disappears without being
-- stored (a crash, the game cleaning the area, LS:MP), it comes back where it
-- was. When the server starts, the vehicles out come back where they were
-- left. Destroyed: to the impound. /dv: to the impound too.

local function persistent() return enabled() and Config.Vehicles.persistent ~= false end
Vehicles.places = {} -- plate -> { x, y, z, h, d, locked }, as last saved

local function rememberSpawned() pcall(lsmp.storage.set, "vehSpawned", Vehicles.spawned) end

local function readPlace(netId)
  local c = Util.vec(lsmp.getEntityCoords(netId))
  if not c then return nil end
  -- The heading: from the sync data (lsmp.getEntityHeading gave 0 for a
  -- parked vehicle), its rotation, then getEntityHeading.
  local okH, h = false, nil
  local okS, st = pcall(function() return Util.api("getEntitySyncState") and lsmp.getEntitySyncState(netId) end)
  if okS and type(st) == "table" then
    h = Util.toNumber(st.heading) or (Util.vec(st.rotation) and Util.vec(st.rotation).z)
    okH = h ~= nil
  end
  local getH = Util.api("getEntityHeading")
  if not okH and getH then okH, h = pcall(getH, netId) end
  if okH and Util.toNumber(h) and h < 0 then h = h + 360.0 end
  local okD, d = pcall(function() return Util.api("getEntityDimension") and lsmp.getEntityDimension(netId) end)
  local okL, locked = pcall(lsmp.getEntityMeta, netId, "rlx:locked")
  return { x = math.floor(c.x * 100) / 100, y = math.floor(c.y * 100) / 100, z = math.floor(c.z * 100) / 100,
    h = math.floor(((okH and Util.toNumber(h)) or 0) * 10) / 10, d = okD and Util.toInt(d) or 0,
    locked = okL and locked ~= nil and locked ~= lsmp.null and locked or nil }
end

local function savePlace(plate, place)
  Vehicles.places[plate] = place
  DB.run("veh_set_location", { place and DB.encode(place) or "", plate })
end

-- The damage as the other players see it, into the saved properties (the DB
-- only: the entity's meta is not rewritten, its clients keep their state).
-- The damage last written, per plate: the database is read and written only
-- when it changed (not every vehicle every 20 s).
Vehicles.damage = {}
local function saveDamage(plate, netId)
  local ok, st = pcall(function() return Util.api("getEntitySyncState") and lsmp.getEntitySyncState(netId) end)
  if not ok or type(st) ~= "table" then return nil end
  if st.blownUp or st.wrecked then return "wrecked" end
  local eng, body = Util.toNumber(st.engineHealth), Util.toNumber(st.bodyHealth)
  local last = Vehicles.damage[plate]
  if last and (not eng or math.abs(last.engine - eng) < 5) and (not body or math.abs(last.body - body) < 5) then return nil end
  local v = Vehicles.get(plate)
  if not v then return nil end
  local p = v.props or {}
  local changed = false
  if eng and math.abs((p.engineHealth or 1000) - eng) >= 5 then p.engineHealth = math.floor(eng * 10) / 10; changed = true end
  if body and math.abs((p.bodyHealth or 1000) - body) >= 5 then p.bodyHealth = math.floor(body * 10) / 10; changed = true end
  if changed then p.plate = plate; DB.run("veh_set_props", { DB.encode(p), plate }) end
  Vehicles.damage[plate] = { engine = p.engineHealth or eng or 1000, body = p.bodyHealth or body or 1000 }
  return nil
end

-- The game that simulates an owned vehicle (driven or parked) reports its
-- damage when it changes (client/game.lua). Only the damage is taken from the
-- client (never the looks), and only from the game that simulates it (or a
-- player next to it). It is saved and put in the meta "rlx:damage": every game
-- that sees the vehicle (or will see it, after a restart) puts it back.
local DAMAGE_LIMITS = { windows = 8, doors = 6, tyres = 10, bumpers = 2, deformation = 40 }
-- Damage from a client, cleaned: numbers within the game's limits, lists of
-- indexes, dents { x, y, z, d }.
local function cleanDamage(damage)
  local clean = {}
  for _, k in ipairs({ "engineHealth", "bodyHealth", "tankHealth" }) do
    local v = Util.toNumber(damage[k])
    if v then clean[k] = Util.clamp(v, -4000, 1000) end
  end
  for _, k in ipairs({ "windows", "doors", "tyres", "bumpers" }) do
    local list = damage[k]
    if type(list) == "table" and #list <= DAMAGE_LIMITS[k] then
      local out = {}
      local top = k == "bumpers" and 1 or 47
      for _, i in ipairs(list) do local n = Util.toInt(i); if n and n >= 0 and n <= top then out[#out + 1] = n end end
      clean[k] = out
    end
  end
  if type(damage.deformation) == "table" and #damage.deformation <= DAMAGE_LIMITS.deformation then
    local out = {}
    for _, d in ipairs(damage.deformation) do
      if type(d) == "table" then
        local x, y, z, m = Util.toNumber(d.x), Util.toNumber(d.y), Util.toNumber(d.z), Util.toNumber(d.d)
        if x and y and z and m then out[#out + 1] = { x = Util.clamp(x, -10, 10), y = Util.clamp(y, -10, 10), z = Util.clamp(z, -10, 10), d = Util.clamp(m, 0, 3) } end
      end
    end
    clean.deformation = out
  end
  return clean
end
Vehicles.cleanDamage = cleanDamage

local lastReport = {}
lsmp.onClient("rlx:vehicleDamage", function(source, netId, damage)
  netId = Util.toInt(netId)
  if not netId or type(damage) ~= "table" or not Players[source] then return end
  local now = lsmp.nowMs()
  local key = source .. ":" .. netId
  if lastReport[key] and now - lastReport[key] < 1500 then return end
  lastReport[key] = now
  local plate = lsmp.entityExists(netId) and lsmp.getEntityMeta(netId, "rlx:plate")
  if type(plate) ~= "string" or Vehicles.spawned[plate] ~= netId then return end
  local okO, owner = pcall(function() return Util.api("getEntityOwner") and lsmp.getEntityOwner(netId) end)
  if not (okO and owner == source) then
    local ped = lsmp.getPlayerPed(source)
    local a, b = ped and Util.vec(lsmp.getEntityCoords(ped)), Util.vec(lsmp.getEntityCoords(netId))
    if not a or not b or Util.distance(a, b) > 15.0 then return end
  end
  local clean = cleanDamage(damage)
  pcall(lsmp.setEntityMeta, netId, "rlx:damage", clean)
  lsmp.createThread(function()
    local veh = Vehicles.get(plate)
    if not veh then return end
    local p = veh.props or {}
    for k in pairs(Vehicles.DAMAGE_KEYS) do p[k] = clean[k] end
    p.plate = plate
    DB.run("veh_set_props", { DB.encode(p), plate })
    Vehicles.damage[plate] = { engine = p.engineHealth or 1000, body = p.bodyHealth or 1000 }
  end)
end)
lsmp.on("playerLeave", function(src)
  for k in pairs(lastReport) do if k:match("^" .. src .. ":") then lastReport[k] = nil end end
end)

-- A vehicle lost (destroyed, deleted by staff): not in the world, not in a
-- garage: the impound has it.
function Vehicles.lost(plate, why)
  plate = cleanPlate(plate)
  if not plate then return false end
  Vehicles.spawned[plate] = nil
  Vehicles.damage[plate] = nil
  rememberSpawned()
  savePlace(plate, nil)
  lsmp.emit("rlx:vehicleLost", plate, why or "lost")
  return true
end

-- Brings back a vehicle out at its saved place.
local function respawnAt(v, place)
  local data = Hooks.run("vehicleRestore", { plate = v.plate, citizenid = v.owner, model = v.model, place = Util.deepCopy(place) }, { "plate", "citizenid", "model" })
  if not data then return nil end
  if type(data.place) == "table" and Util.vec(data.place) then place = data.place end
  local props = v.props or {}
  local netId, err = Vehicles.create(v.model, { x = place.x, y = place.y, z = place.z }, {
    heading = place.h or 0.0, dimension = place.d or 0, props = props, plate = v.plate,
  })
  if not netId then
    lsmp.warn(("[RLX] persistent vehicle %s not put back: %s"):format(v.plate, tostring(err)))
    return nil
  end
  -- The game that will simulate it turns it the way it was parked (the
  -- heading given at creation is not always kept): client/game.lua.
  pcall(lsmp.setEntityMeta, netId, "rlx:restore", { x = place.x, y = place.y, z = place.z, h = (Util.toNumber(place.h) or 0) + 0.0 })
  setTimeout(function()
    if lsmp.entityExists(netId) and Vehicles.spawned[v.plate] == netId then pcall(lsmp.setEntityMeta, netId, "rlx:restore", nil) end
  end, 120000)
  if place.locked ~= nil then pcall(lsmp.setEntityMeta, netId, "rlx:locked", place.locked) end
  if place.locked == true and CarKeys and CarKeys.applyLock then CarKeys.applyLock(netId, true) end
  Vehicles.spawned[v.plate] = netId
  Vehicles.places[v.plate] = place
  lsmp.emit("rlx:vehicleSpawned", v.plate, netId, v.owner)
  lsmp.emit("rlx:vehicleRestored", v.plate, netId)
  return netId
end

function Vehicles.persistTick()
  if not persistent() then return end
  local changed = false
  for plate, netId in pairs(Vehicles.spawned) do
    if lsmp.entityExists(netId) and lsmp.getEntityMeta(netId, "rlx:plate") == plate then
      if saveDamage(plate, netId) == "wrecked" then
        local v = Vehicles.get(plate)
        Vehicles.lost(plate, "wrecked")
        local owner = v and PlayerByCitizen[v.owner]
        if owner then Players[owner]:showNotification(L("vehicle_persist_impounded", plate), "error") end
        changed = true
      else
        local place = readPlace(netId)
        local old = Vehicles.places[plate]
        if place and (not old or math.abs(old.x - place.x) + math.abs(old.y - place.y) + math.abs(old.z - place.z) > 1.0
          or math.abs((old.h or 0) - place.h) > 10 or old.d ~= place.d or old.locked ~= place.locked) then
          savePlace(plate, place)
        end
      end
    else
      -- Gone without being stored: back at its last place.
      local v = Vehicles.get(plate)
      local place = Vehicles.places[plate]
      Vehicles.spawned[plate] = nil
      changed = true
      if v and not v.stored and place then respawnAt(v, place) end
    end
  end
  if changed then rememberSpawned() end
end

-- At start: the vehicles out come back where they were left (or, without
-- persistence, go back to their garage). After a hot reload of rlx, the
-- entities still there are taken back as they are.
function Vehicles.init()
  if not enabled() then return end
  if not persistent() then DB.run("veh_all_stored", {}); return end
  local okS, before = pcall(lsmp.storage.get, "vehSpawned")
  before = okS and type(before) == "table" and before or {}
  DB.run("veh_out_unplaced", {})
  local rows = DB.run("veh_out", {}) or {}
  local back, kept = 0, 0
  for _, r in ipairs(rows) do
    local v = row(r)
    local place = DB.decode(r.location, nil)
    local netId = Util.toInt(before[v.plate])
    if netId and lsmp.entityExists(netId) and lsmp.getEntityMeta(netId, "rlx:plate") == v.plate then
      Vehicles.spawned[v.plate] = netId
      Vehicles.places[v.plate] = place
      kept = kept + 1
    elseif type(place) == "table" and Util.toNumber(place.x) then
      if respawnAt(v, place) then back = back + 1 end
    end
  end
  rememberSpawned()
  if back + kept > 0 then lsmp.log(("[RLX] persistent vehicles: %d put back, %d kept"):format(back, kept)) end
end

setInterval(function()
  if persistent() and DB.ready then lsmp.createThread(Vehicles.persistTick) end
end, math.max(5, Config.Vehicles.persistSeconds or 20) * 1000)

-- Shutdown: the last places are written.
lsmp.on("serverStop", function()
  if not persistent() or not DB.ready then return end
  for plate, netId in pairs(Vehicles.spawned) do
    if lsmp.entityExists(netId) then
      local place = readPlace(netId)
      if place then savePlace(plate, place) end
    end
  end
end)
