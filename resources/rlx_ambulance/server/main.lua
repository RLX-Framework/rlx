-- RLX Ambulance (server): F6 actions of the EMS, distress calls, respawn
-- delay while a paramedic is on duty, cloakroom, pharmacy, vehicles,
-- hospital reception. Uses only RLX's public API (and rlx_dispatch,
-- rlx_vehiclekeys when they run).

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Care is paid, reviving is rewarded.",
  items = "Medical items used and taken from the pharmacy.",
  characters = "Duty and work clothes.",
  players = "Revives and heals people.",
  societies = "The hospital cashes the care.",
  vehicles = "Brings out the ambulances.",
})

local T = RLX.Translator(Locales)
local C = AmbulanceConfig
local JOB = C.job

local function notify(src, text, kind, ms) RLX.Notify(src, text, kind or "info", ms) end
local function nameOf(src) local p = RLX.GetPlayer(src); return p and p.name or "?" end

-- An LS:MP function of a recent server, or nil.
local function lsmpFn(name)
  local ok, f = pcall(function() return lsmp[name] end)
  return ok and type(f) == "function" and f or nil
end

local function itemLabel(name)
  local def = RLX.GetItem(name)
  return def and def.label or name
end

-- The player on duty in the EMS, or nil.
local function medic(src)
  local x = RLX.GetPlayer(src)
  if not x or x.job.name ~= JOB or not x.job.onDuty then return nil end
  return x
end

local function onDutyCount() return #(RLX.GetPlayersByJob(JOB, true) or {}) end

---------------------------------------------------------------------------
-- Respawn delay: longer while a paramedic can come.
---------------------------------------------------------------------------

local function refreshDelay()
  if not C.respawnWithEms then return end
  RLX.SetRespawnDelay(onDutyCount() > 0 and C.respawnWithEms or nil)
end
RLX.On("dutyChanged", refreshDelay)
RLX.On("jobChanged", refreshDelay)
RLX.On("playerLoaded", refreshDelay)
RLX.On("playerLogout", refreshDelay)
lsmp.createThread(refreshDelay)
lsmp.on("resourceStop", function(name)
  if name == lsmp.getResourceName() and C.respawnWithEms then pcall(RLX.SetRespawnDelay, nil) end
end)

lsmp.onCall("rlx_ambulance:onDuty", function(caller)
  if caller ~= nil then return nil end
  return onDutyCount()
end)

---------------------------------------------------------------------------
-- Distress call of an unconscious player
---------------------------------------------------------------------------

-- Sends an alert through rlx_dispatch, or a plain notification without it.
local function alert(def)
  local ok, id = pcall(lsmp.call, "rlx_dispatch:send", def)
  if ok and math.type(id) == "integer" then return id, onDutyCount() end
  return nil, RLX.NotifyJob(JOB, def.title .. " — " .. (def.text or ""), "warning", true, 9000) or 0
end

if C.distress.enabled then
  RLX.RegisterNetEvent("rlx_ambulance:distress", { rate = 2 }, function(source)
    local x = RLX.GetPlayer(source)
    if not x or not x.isDead() then return end
    local ok, left = RLX.Cooldown(source, "ambulance:distress", C.distress.cooldown * 1000)
    if not ok then return notify(source, T("distress_wait", math.ceil((left or 0) / 1000)), "error") end
    local id, reached = alert({
      job = JOB, title = T("distress_title"), text = T("distress_text", x.name),
      coords = RLX.GetPlayerCoords(source), caller = source, sprite = C.distress.sprite, color = C.distress.color, code = "EMS", icon = "ems",
    })
    lsmp.emitClient(source, "rlx_ambulance:distressSent", reached or 0)
    lsmp.emit("rlx_ambulance:distress", source, id)
  end)
end

---------------------------------------------------------------------------
-- F6 actions
---------------------------------------------------------------------------

-- Uses one item (nil: none needed). false + message if missing.
local function useItem(x, item)
  if not item then return true end
  if x.getItemCount(item) < 1 then
    notify(x.source, T("need_item", itemLabel(item)), "error")
    return false
  end
  return true
end

-- true, or false and why (told to the paramedic).
local function consume(x, item)
  if not item then return true end
  local ok, why = x.removeItem(item, 1)
  if not ok then notify(x.source, why or "?", "error") end
  return ok
end

RLX.RegisterJobAction({
  id = "revive", label = T("revive"), description = T("revive_desc"),
  job = JOB, target = "player", distance = 2.5, order = 10,
}, function(source, target)
  local x, t = RLX.GetPlayer(source), RLX.GetPlayer(target)
  if not x or not t then return end
  if not t.isDead() then return notify(source, T("not_dead"), "error") end
  if not useItem(x, C.reviveItem) then return end
  if not RLX.ProgressBar(source, { label = T("reviving"), duration = 9000, anim = { dict = "mini@cpr@char_a@cpr_str", clip = "cpr_pumpchest" } }) then return end
  -- Checked again after the 9 s: still unconscious, still the item.
  t = RLX.GetPlayer(target)
  if not t or not t.isDead() or not medic(source) or not useItem(x, C.reviveItem) then return end
  if not consume(x, C.reviveItem) then return end
  local ok, why = RLX.Revive(target)
  if not ok then
    -- Refused (a hook, the person left): the item comes back, no reward.
    if C.reviveItem then x.addItem(C.reviveItem, 1) end
    return notify(source, why or "?", "error")
  end
  notify(source, T("revived", t.name), "success")
  if (C.reviveReward or 0) > 0 then
    local paid, err = x.addAccountMoney(C.rewardAccount or "bank", C.reviveReward, "ems:revive")
    notify(source, paid and T("reward", C.reviveReward) or err or "?", paid and "success" or "error")
  end
  RLX.Log("ambulance", "Revive", ("%s revived %s"):format(x.name, t.name), "info")
  lsmp.emit("rlx_ambulance:revived", source, target)
end)

local function heal(source, target, item, amount)
  local x, t = RLX.GetPlayer(source), RLX.GetPlayer(target)
  if not x or not t then return end
  if t.isDead() then return notify(source, T("is_dead"), "error") end
  if not useItem(x, item) then return end
  if not RLX.ProgressBar(source, { label = T("healing"), duration = 5000, anim = { dict = "missheistdockssetup1clipboard@idle_a", clip = "idle_a" } }) then return end
  if not medic(source) or not useItem(x, item) then return end
  if not consume(x, item) then return end
  lsmp.emitClient(target, "rlx_ambulance:heal", amount)
  notify(source, T("heal_done"), "success")
end

RLX.RegisterJobAction({
  id = "heal_small", label = T("heal_small"), description = T("heal_small_desc"),
  job = JOB, target = "player", distance = 2.5, order = 20,
}, function(source, target) heal(source, target, C.smallHealItem, C.smallHeal or 40) end)

RLX.RegisterJobAction({
  id = "heal_big", label = T("heal_big"), description = T("heal_big_desc"),
  job = JOB, target = "player", distance = 2.5, order = 21,
}, function(source, target) heal(source, target, C.bigHealItem, 100) end)

RLX.RegisterJobAction({
  id = "diagnose", label = T("diagnose"), description = T("diagnose_desc"),
  job = JOB, target = "player", distance = 3.0, order = 30,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  local info = RLX.GetDeathInfo(target)
  if info and info.dead then
    local s = info.since or 0
    return notify(source, T("diag_dead", t.name, s >= 60 and T("diag_min", s // 60) or T("diag_sec", s)), "warning", 7000)
  end
  local h = lsmp.callClient(target, "rlx_ambulance:health")
  local pct = type(h) == "table" and tonumber(h.pct) or nil
  notify(source, T("diag_alive", t.name, pct and math.floor(pct + 0.5) or "?"), "info", 7000)
end)

-- In / out of a vehicle: the server places the ped (LS:MP 0.6.9), or the
-- patient's game does it.
local function freeSeat(veh)
  local get = lsmpFn("getPedInVehicleSeat")
  for _, seat in ipairs({ 2, 3, 1 }) do
    local ok, ped = pcall(function() return get and get(veh, seat) end)
    if not get or (ok and not ped) then return seat end
  end
  return nil
end

RLX.RegisterJobAction({
  id = "put_in", label = T("put_in"), description = T("put_in_desc"),
  job = JOB, target = "player", distance = 3.0, order = 40,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  if t.isDead() then return notify(source, T("is_dead"), "error") end
  local coords = RLX.GetPlayerCoords(source)
  local veh = coords and RLX.GetClosestVehicle(coords, 6.0)
  if not veh then return notify(source, T("no_vehicle"), "error") end
  local seat = freeSeat(veh)
  if not seat then return notify(source, T("no_seat"), "error") end
  local put, ped = lsmpFn("setPedIntoVehicle"), lsmp.getPlayerPed(target)
  if not (put and ped and put(ped, veh, seat)) then lsmp.emitClient(target, "rlx_ambulance:seat", veh, seat) end
end)

RLX.RegisterJobAction({
  id = "take_out", label = T("take_out"), description = T("take_out_desc"),
  job = JOB, target = "player", distance = 4.0, order = 41,
}, function(source, target)
  local ped = lsmp.getPlayerPed(target)
  local veh = ped and lsmp.getVehiclePedIsIn(ped)
  if not veh then return notify(source, T("not_in_vehicle"), "error") end
  local leave = lsmpFn("taskLeaveVehicle")
  if not (leave and leave(ped, veh, { flags = 16 })) then lsmp.emitClient(target, "rlx_ambulance:leave") end
end)

---------------------------------------------------------------------------
-- Cloakroom: duty, uniform
---------------------------------------------------------------------------

local function wearUniform(src, x)
  local outfit = C.outfits[x.sex == "f" and "f" or "m"]
  if outfit then RLX.SetOutfit(src, outfit) end
end

RLX.AddPoint({
  id = "ems_cloakroom", coords = Hospital.cloakroom, radius = 1.5, text = T("cloakroom_help"), job = JOB, onFoot = true,
  marker = { type = 20, size = { x = 0.5, y = 0.5, z = 0.5 }, color = { r = 255, g = 90, b = 95, a = 170 }, rotate = true, offsetZ = 0.0 },
}, function(source, action)
  if action ~= "press" then return end
  local x = RLX.GetPlayer(source)
  if not x or x.job.name ~= JOB then return end
  local choice = RLX.OpenMenu(source, { title = T("cloakroom"), subtitle = x.job.label, items = {
    { label = x.job.onDuty and T("duty_off") or T("duty_on"), value = "duty" },
    { label = T("uniform"), value = "uniform" },
    { label = T("civilian"), value = "civilian" },
  } })
  x = RLX.GetPlayer(source)
  if not choice or not x or x.job.name ~= JOB then return end
  if choice == "duty" then
    local on = not x.job.onDuty
    x.setDuty(on)
    notify(source, on and T("now_on_duty") or T("now_off_duty"), "success")
    if on then wearUniform(source, x) else RLX.ResetOutfit(source) end
  elseif choice == "uniform" then wearUniform(source, x)
  else RLX.ResetOutfit(source) end
end)

---------------------------------------------------------------------------
-- Pharmacy (on duty)
---------------------------------------------------------------------------

RLX.AddPoint({
  id = "ems_pharmacy", coords = Hospital.pharmacy, radius = 1.5, text = T("pharmacy_help"), job = JOB, onDuty = true, onFoot = true,
  marker = { type = 20, size = { x = 0.5, y = 0.5, z = 0.5 }, color = { r = 47, g = 191, b = 113, a = 170 }, rotate = true, offsetZ = 0.0 },
}, function(source, action)
  if action ~= "press" then return end
  local x = medic(source)
  if not x then return notify(source, T("off_duty"), "error") end
  local items = {}
  for i, p in ipairs(C.pharmacy) do
    local have = x.getItemCount(p.item)
    items[i] = { label = itemLabel(p.item), rightLabel = T("have", have, p.max), value = i, disabled = have >= p.max }
  end
  local i = RLX.OpenMenu(source, { title = T("pharmacy"), items = items })
  local p = i and C.pharmacy[i]
  x = medic(source)
  if not p or not x then return end
  local n = p.max - x.getItemCount(p.item)
  if n <= 0 then return notify(source, T("full"), "error") end
  if not x.canCarryItem(p.item, n) then n = 1 end
  if not x.canCarryItem(p.item, n) then return notify(source, T("too_heavy"), "error") end
  local ok, why = x.addItem(p.item, n)
  notify(source, ok and T("took", itemLabel(p.item), n) or why or "?", ok and "success" or "error")
end)

---------------------------------------------------------------------------
-- Job vehicles
---------------------------------------------------------------------------

local spawned = {} -- [netId] = citizenid

local function storeNear(source)
  local coords = RLX.GetPlayerCoords(source)
  if not coords then return false end
  local ped = lsmp.getPlayerPed(source)
  local inside = ped and lsmp.getVehiclePedIsIn(ped)
  local list = inside and { inside } or RLX.GetVehiclesInRadius(coords, 12.0) or {}
  for _, netId in ipairs(list) do
    if spawned[netId] then
      spawned[netId] = nil
      lsmp.deleteEntity(netId)
      return true
    end
  end
  return false
end

RLX.AddPoint({
  id = "ems_garage", coords = Hospital.garage, radius = 2.0, text = T("garage_help"), job = JOB, onDuty = true,
  marker = { type = 36, size = { x = 0.8, y = 0.8, z = 0.8 }, color = { r = 255, g = 90, b = 95, a = 170 }, rotate = true, offsetZ = 0.0 },
}, function(source, action)
  if action ~= "press" then return end
  local x = medic(source)
  if not x then return notify(source, T("off_duty"), "error") end
  local items = {}
  for i, v in ipairs(C.vehicles) do
    items[#items + 1] = { label = v.label, value = i, disabled = x.job.grade < (v.grade or 0) }
  end
  items[#items + 1] = { label = T("store"), value = "store" }
  local choice = RLX.OpenMenu(source, { title = T("garage"), subtitle = x.job.label, items = items })
  x = medic(source)
  if not choice or not x then return end
  if choice == "store" then
    return notify(source, storeNear(source) and T("stored") or T("nothing_to_store"), "info")
  end
  local v = C.vehicles[choice]
  if not v or x.job.grade < (v.grade or 0) then return end
  local spot = Hospital.vehicleSpawn
  if not RLX.IsSpotFree(spot, 3.0) then return notify(source, T("spot_taken"), "error") end
  local plate = (C.platePrefix or "EMS") .. tostring(math.random(100, 999))
  local netId, err = RLX.SpawnVehicle(v.model, spot, { owner = source, warp = true, plate = plate, props = { plate = plate } })
  if not netId then return notify(source, T("spawn_failed", tostring(err)), "error") end
  spawned[netId] = x.citizenid
  pcall(lsmp.call, "rlx_vehiclekeys:give", source, plate)
  notify(source, T("spawned", v.label), "success")
end)

---------------------------------------------------------------------------
-- Hospital reception: treated for a price when no paramedic is on duty.
---------------------------------------------------------------------------

if C.checkIn.enabled then
  RLX.AddPoint({
    id = "ems_reception", coords = Hospital.reception, radius = 1.5, text = T("reception_help"), onFoot = true,
    marker = { type = 20, size = { x = 0.5, y = 0.5, z = 0.5 }, color = { r = 61, g = 139, b = 255, a = 170 }, rotate = true, offsetZ = 0.0 },
  }, function(source, action)
    if action ~= "press" then return end
    local x = RLX.GetPlayer(source)
    if not x or x.isDead() then return end
    if onDutyCount() > (C.checkIn.maxOnDuty or 0) then return notify(source, T("reception_ems"), "info", 7000) end
    local price = C.checkIn.price or 0
    if price > 0 and not RLX.Confirm(source, { title = T("reception"), text = T("reception_text", price) }) then return end
    x = RLX.GetPlayer(source)
    if not x then return end
    local account
    if price > 0 then
      account = x.removeMoney(price, "hospital") and "money" or x.removeAccountMoney("bank", price, "hospital") and "bank"
      if not account then return notify(source, T("no_money"), "error") end
    end
    if not RLX.ProgressBar(source, { label = T("reception_progress"), duration = C.checkIn.duration or 8000 }) then
      -- Not treated: the money back, even if they left meanwhile.
      if account and not x.addAccountMoney(account, price, "hospital-refund") then
        RLX.AddAccountMoneyOffline(x.citizenid, account, price, "hospital-refund")
      end
      return
    end
    -- The hospital cashes the price once the person is treated.
    if account and C.checkIn.society then RLX.AddSocietyMoney(JOB, price, "hospital:" .. x.citizenid) end
    lsmp.emitClient(source, "rlx_ambulance:heal", 100) -- (says "You were treated.")
  end)
end

RLX.AddBlip({ id = "hospital", coords = Hospital.blip.coords, sprite = Hospital.blip.sprite, color = Hospital.blip.color, label = Hospital.blip.label, shortRange = true })
