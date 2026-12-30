-- RLX: vehicle keys and locks (vehicles module).
--
-- Keys are items (Config.Vehicles.keyItems, on by default): a car_key copy
-- names its plate. Whoever holds it may lock the vehicle; it is handed over,
-- stolen, stored, like any item. The owner receives one when their vehicle comes
-- out (garage, dealership) and they hold none. Temporary keys (a rental, a job
-- vehicle) can be given without an item: { temporary = true }, until the
-- character leaves. With keyItems = false: the owner, and the keys given.
-- A locked vehicle: entity meta "rlx:locked" (every player applies it) and,
-- with LS:MP 0.6.9+, the server lock itself.
--
--   RLX.GiveVehicleKeys(source, plate[, { temporary = true }])   RLX.RemoveVehicleKeys(source, plate)
--   RLX.HasVehicleKeys(source, plate)                            RLX.GetVehicleKeys(source)
--   RLX.SetVehicleLocked(netId, true, source)                    RLX.IsVehicleLocked(netId)
-- Hook "lockVehicle" (source, netId, plate, locked): block it.
-- Events rlx:vehicleKeysChanged (source, plate, has), rlx:vehicleLockChanged (netId, plate, locked, source).

CarKeys = { lent = {}, owners = {} }

local ITEM = "car_key"
local function enabled() return Modules.on("vehicles") end
local function itemMode() return (Config.Vehicles or {}).keyItems ~= false and Registry.items[ITEM] ~= nil end

local function plateOf(v) return Vehicles.cleanPlate(v) end

local function ownerOf(plate)
  local o = CarKeys.owners[plate]
  if o == nil then
    local v = Vehicles.get(plate)
    o = v and v.owner or false
    CarKeys.owners[plate] = o
  end
  return o or nil
end

lsmp.on("rlx:vehicleOwnerChanged", function(plate, cid) CarKeys.owners[plate] = cid or false end)
lsmp.on("rlx:vehicleAdded", function(plate) CarKeys.owners[plate] = nil end)
lsmp.on("rlx:vehicleRemoved", function(plate) CarKeys.owners[plate] = nil end)

-- Keys kept with the character by an older RLX (metadata "vehicleKeys").
local function keptOf(P)
  local k = P.metadata and P.metadata.vehicleKeys
  return type(k) == "table" and k or {}
end

local function keyItems(P, plate)
  local out = {}
  for i, st in ipairs(P:rawInventory()) do
    if st.name == ITEM and type(st.metadata) == "table" and (plate == nil or st.metadata.plate == plate) then out[#out + 1] = i end
  end
  return out
end

function CarKeys.has(src, plate)
  local P = Players[Util.toInt(src) or -1]
  plate = plateOf(plate)
  if not P or not plate then return false end
  local lent = CarKeys.lent[P.citizenid]
  if lent and lent[plate] then return true end
  if keptOf(P)[plate] then return true end
  if itemMode() then return #keyItems(P, plate) > 0 end
  return ownerOf(plate) == P.citizenid
end

local function keyItem(P, plate)
  local v = Vehicles.get(plate)
  local model = v and v.model and (v.model:sub(1, 1):upper() .. v.model:sub(2)) or nil
  return P:addItem(ITEM, 1, {
    plate = plate,
    label = L("carkey_label", plate),
    description = model and L("carkey_description_model", model, plate) or L("carkey_description", plate),
  })
end

-- A key: an item (default), or temporary keys without an item ({ temporary = true }).
function CarKeys.give(src, plate, opts)
  local P = Players[Util.toInt(src) or -1]
  plate = plateOf(plate)
  if not P then return false, E("cmd_not_loaded") end
  if not plate then return false, "invalid plate" end
  opts = type(opts) == "table" and opts or {}
  local hooked, why = Hooks.run("giveVehicleKeys", { source = P.source, plate = plate, temporary = opts.temporary == true }, { "plate", "temporary" })
  if not hooked then return false, why or E("refused") end
  if itemMode() and not opts.temporary then
    local ok, why = keyItem(P, plate)
    if not ok then return false, why end
  elseif opts.keep and not itemMode() then
    local kept = keptOf(P)
    kept[plate] = true
    P:setMeta("vehicleKeys", kept)
  else
    CarKeys.lent[P.citizenid] = CarKeys.lent[P.citizenid] or {}
    CarKeys.lent[P.citizenid][plate] = true
  end
  lsmp.emit("rlx:vehicleKeysChanged", P.source, plate, true)
  return true
end

-- Every key of this plate the player has: items, temporary and older kept keys.
function CarKeys.remove(src, plate)
  local P = Players[Util.toInt(src) or -1]
  plate = plateOf(plate)
  if not P or not plate then return false end
  local hooked, why = Hooks.run("removeVehicleKeys", { source = P.source, plate = plate }, { "plate" })
  if not hooked then return false, why or E("refused") end
  local had = false
  local lent = CarKeys.lent[P.citizenid]
  if lent and lent[plate] then lent[plate] = nil; had = true end
  local kept = keptOf(P)
  if kept[plate] then
    kept[plate] = nil
    P:setMeta("vehicleKeys", next(kept) and kept or nil)
    had = true
  end
  local slots = keyItems(P, plate)
  for i = #slots, 1, -1 do
    if P:removeItem(ITEM, 1, slots[i]) then had = true end
  end
  if had then lsmp.emit("rlx:vehicleKeysChanged", P.source, plate, false) end
  return had
end

-- { { plate, owned = true|false, item = true|false, temporary = true|false } }
function CarKeys.list(src)
  local P = Players[Util.toInt(src) or -1]
  if not P then return nil, E("cmd_not_loaded") end
  local out, seen = {}, {}
  local function add(plate, e)
    if seen[plate] then return end
    seen[plate] = true
    e.plate = plate
    e.owned = ownerOf(plate) == P.citizenid
    out[#out + 1] = e
  end
  for _, i in ipairs(keyItems(P)) do add(P:rawInventory()[i].metadata.plate, { item = true }) end
  for plate in pairs(CarKeys.lent[P.citizenid] or {}) do add(plate, { temporary = true }) end
  for plate in pairs(keptOf(P)) do add(plate, { kept = true }) end
  if not itemMode() then
    for _, v in ipairs(Vehicles.getByOwner(P.citizenid) or {}) do add(v.plate, {}) end
  end
  return out
end

-- The lock of the game: the lock mode kept by the server for the vehicle's
-- whole life (LS:MP setVehicleLockState: it survives streaming and a change of
-- driver), otherwise the order sent to the player who simulates it.
function CarKeys.applyLock(netId, locked)
  local keep = Util.api("setVehicleLockState")
  if keep then
    local ok, done = pcall(keep, netId, locked and 2 or 1)
    if ok and done then return true end
  end
  local set = Util.api("setVehicleDoorsLocked")
  if set then pcall(set, netId, locked and 2 or 1) end
  return set ~= nil
end

function CarKeys.isLocked(netId)
  netId = Util.toInt(netId)
  return netId ~= nil and lsmp.entityExists(netId) and lsmp.getEntityMeta(netId, "rlx:locked") == true
end

-- src (optional): who locks it, for the hook and the event.
function CarKeys.setLocked(netId, locked, src)
  netId = Util.toInt(netId)
  if not netId or not lsmp.entityExists(netId) or lsmp.getEntityType(netId) ~= "vehicle" then return false, E("stash_no_vehicle") end
  locked = locked == true
  local plate = Vehicles.plateOf(netId)
  local data, why = Hooks.run("lockVehicle", { source = Util.toInt(src), netId = netId, plate = plate, locked = locked }, { "netId", "plate", "locked" })
  if not data then return false, why or E("refused") end
  lsmp.setEntityMeta(netId, "rlx:locked", locked or nil)
  CarKeys.applyLock(netId, locked)
  lsmp.emit("rlx:vehicleLockChanged", netId, plate, locked, Util.toInt(src))
  return true
end

lsmp.on("rlx:playerLogout", function(_, _, citizenid) if citizenid then CarKeys.lent[citizenid] = nil end end)

-- An owned vehicle comes out (garage, dealership): its owner gets a key if they hold none.
lsmp.on("rlx:vehicleSpawned", function(plate)
  if not enabled() or not itemMode() then return end
  lsmp.createThread(function()
    local cid = ownerOf(plateOf(plate) or "")
    local src = cid and PlayerByCitizen[cid]
    local P = src and Players[src]
    if P and #keyItems(P, plateOf(plate)) == 0 then CarKeys.give(src, plate) end
  end)
end)

-- Keys as items arrive on a server with vehicles already out: once per
-- character, a key for each owned vehicle.
lsmp.on("rlx:playerLoaded", function(src)
  if not enabled() or not itemMode() then return end
  lsmp.createThread(function()
    local P = Players[src]
    if not P or P.guest or (P.metadata and P.metadata.carKeys) then return end
    for _, v in ipairs(Vehicles.getByOwner(P.citizenid) or {}) do
      if #keyItems(P, v.plate) == 0 then CarKeys.give(src, v.plate) end
    end
    P:setMeta("carKeys", true)
  end)
end)

function Player:hasVehicleKeys(plate) return CarKeys.has(self.source, plate) end
