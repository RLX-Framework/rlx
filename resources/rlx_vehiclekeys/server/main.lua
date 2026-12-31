-- RLX Vehicle Keys (server): the L key and the targeting options to lock a
-- vehicle, /givekeys, lockpicking. Who has the keys and the lock itself are
-- in the RLX core (RLX.HasVehicleKeys, RLX.GiveVehicleKeys, RLX.SetVehicleLocked):
-- any resource uses them, with or without this one. A locked vehicle keeps
-- its trunk closed.
--
-- Older calls still answered:
--   lsmp.call("rlx_vehiclekeys:has", source, plate) -> bool
--   lsmp.call("rlx_vehiclekeys:give", source, plate)
--   lsmp.call("rlx_vehiclekeys:setLocked", netId, bool)

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  vehicles = "Keys and locks.",
  items = "The key given and the lockpick.",
  hooks = "A locked trunk stays closed.",
})

local T = RLX.Translator(Locales)

local function near(src, netId, dist)
  local ped = lsmp.getPlayerPed(src)
  local a, b = ped and lsmp.getEntityCoords(ped), lsmp.getEntityCoords(netId)
  if not a or not b then return false end
  local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
  return dx * dx + dy * dy + dz * dz <= (dist + 2.0) ^ 2
end

-- The player presses L (or picks the targeting option).
local function toggle(src, netId, distance)
  netId = math.tointeger(netId)
  if not netId or not lsmp.entityExists(netId) then return false, T("none") end
  local plate = RLX.GetVehiclePlate(netId)
  if not plate or not RLX.HasVehicleKeys(src, plate) then return false, T("no_keys") end
  if not near(src, netId, distance or KeysConfig.distance) then return false, T("none") end
  local now = not RLX.IsVehicleLocked(netId)
  local ok, why = RLX.SetVehicleLocked(netId, now, src)
  if not ok then return false, why or T("none") end
  lsmp.emit("rlx_vehiclekeys:changed", netId, plate, now, src)
  return true, now
end

lsmp.onCall("rlx_vehiclekeys:toggle", function(source, netId)
  local ok, res = toggle(source, netId)
  if not ok then RLX.Notify(source, res, "error"); return nil end
  RLX.Notify(source, res and T("locked") or T("unlocked"), "success")
  return { locked = res }
end)

-- Locked: the trunk stays closed (rlx, stashes module).
RLX.AddHook("openStash", function(d)
  local plate = type(d.stash) == "string" and d.stash:match("^trunk:(.+)$")
  local netId = plate and RLX.GetSpawnedVehicle(plate) or (type(d.stash) == "string" and math.tointeger(tonumber(d.stash:match("^vtrunk:(%d+)$"))))
  if netId and lsmp.entityExists(netId) and lsmp.getEntityMeta(netId, "rlx:locked") == true then return false, T("trunk_locked") end
end)

-- Locked when leaving the garage, if asked.
RLX.On("vehicleSpawned", function(plate, netId)
  if KeysConfig.lockOnSpawn then RLX.SetVehicleLocked(netId, true) end
end)

-- Lend the keys of the vehicle you are in (or next to) to the closest player.
-- /givekeys [player].
for _, cmdName in ipairs({ "givekeys" }) do RLX.RegisterCommand(cmdName, {
  help = T("give_help"), permission = false, console = false,
  params = { { name = "player", type = "player", optional = true } },
}, function(ctx, a)
  local me = ctx.player
  local ped = lsmp.getPlayerPed(ctx.source)
  local netId = ped and lsmp.getVehiclePedIsIn(ped) or (me.coords and RLX.GetClosestVehicle(me.coords, 5.0))
  local plate = netId and RLX.GetVehiclePlate(netId)
  if not plate or not RLX.HasVehicleKeys(ctx.source, plate) then return ctx.reply(T("need_vehicle"), "error") end
  local target = a.player or (me.coords and RLX.GetClosestPlayer(me.coords, 4.0, ctx.source))
  local tx = target and RLX.GetPlayer(target)
  if not tx then return ctx.reply(T("none"), "error") end
  -- Keys as items: you hand over your key (you no longer have it). Otherwise: lent until they leave.
  local items = RLX.GetConfig("Vehicles").keyItems ~= false and RLX.GetItem("car_key") ~= nil
  if items then
    local key
    for _, st in ipairs(me.getInventory() or {}) do
      if st.name == "car_key" and type(st.metadata) == "table" and st.metadata.plate == plate then key = st; break end
    end
    if not key then return ctx.reply(T("no_keys"), "error") end
    -- The same hook as RLX.GiveVehicleKeys: a resource can still refuse it.
    local allowed, why = RLX.RunHook("giveVehicleKeys", { source = target, plate = plate, temporary = false })
    if not allowed then return ctx.reply(why or T("none"), "error") end
    -- That very key changes hands: never one more, never one less.
    local ok, err = RLX.Transaction(function(tx) tx.moveItem(ctx.source, target, "car_key", 1, key.uid or key.metadata) end)
    if not ok then return ctx.reply(err or T("none"), "error") end
    lsmp.emit("rlx:vehicleKeysChanged", target, plate, true)
  else
    RLX.GiveVehicleKeys(target, plate, { temporary = true })
  end
  ctx.reply(T("gave", plate, tx.name), "success")
  tx.showNotification(T("got", me.name, plate), "info")
end) end

-- A key used from the inventory: the remote of its vehicle, within KeysConfig.remoteDistance.
RLX.RegisterUsableItem("car_key", function(source, item)
  local plate = type(item.metadata) == "table" and item.metadata.plate
  local netId = plate and RLX.GetSpawnedVehicle(plate)
  if not netId or not lsmp.entityExists(netId) or not near(source, netId, KeysConfig.remoteDistance or 25.0) then
    return RLX.Notify(source, T("too_far"), "error")
  end
  local ok, res = toggle(source, netId, KeysConfig.remoteDistance or 25.0)
  RLX.Notify(source, ok and (res and T("locked") or T("unlocked")) or res, ok and "success" or "error")
  if ok then lsmp.emitClient(source, "rlx_vehiclekeys:fob", netId) end
end)

---------------------------------------------------------------------------
-- Lockpicking
---------------------------------------------------------------------------

local function lockpick(source, netId)
  local cfg = KeysConfig.lockpick
  local x = RLX.GetPlayer(source)
  if not x or not netId or not lsmp.entityExists(netId) then return end
  if not RLX.IsVehicleLocked(netId) then return x.showNotification(T("not_locked"), "info") end
  if x.getItemCount(cfg.item) < 1 then return end
  if not RLX.ProgressBar(source, { label = T("lockpicking"), duration = cfg.seconds * 1000, anim = { dict = "mini@safe_cracking", clip = "dial_turn_clock_normal" } }) then return end
  if not lsmp.entityExists(netId) or not near(source, netId, 4.0) then return end
  if math.random() < cfg.chance then
    RLX.SetVehicleLocked(netId, false, source)
    x.showNotification(T("picked"), "success")
    lsmp.emit("rlx_vehiclekeys:lockpicked", source, netId, RLX.GetVehiclePlate(netId))
  else
    if cfg.breakOnFail then x.removeItem(cfg.item, 1); x.showNotification(T("pick_broke"), "error")
    else x.showNotification(T("pick_failed"), "error") end
  end
end

-- Targeting options (Alt) on vehicles.
RLX.AddTarget({ id = "lock", label = T("target_lock"), type = "vehicle", owned = true, distance = 6.0, order = 10 }, function(source, info)
  local ok, res = toggle(source, info.netId)
  RLX.Notify(source, ok and (res and T("locked") or T("unlocked")) or res, ok and "success" or "error")
  if ok then lsmp.emitClient(source, "rlx_vehiclekeys:fob", info.netId) end
end)
RLX.AddTarget({ id = "lockpick", label = T("target_pick"), type = "vehicle", item = KeysConfig.lockpick.item, distance = 2.5, order = 50 }, function(source, info)
  lockpick(source, info.netId)
end)

-- Older calls (other resources): answered by the core API.
lsmp.onCall("rlx_vehiclekeys:give", function(caller, src, plate)
  if caller ~= nil then return nil end
  return RLX.GiveVehicleKeys(src, plate) == true
end)
lsmp.onCall("rlx_vehiclekeys:has", function(caller, src, plate)
  if caller ~= nil then return nil end
  return RLX.HasVehicleKeys(src, plate) == true
end)
lsmp.onCall("rlx_vehiclekeys:setLocked", function(caller, netId, on)
  if caller ~= nil then return nil end
  return RLX.SetVehicleLocked(math.tointeger(netId), on) == true
end)
