-- RLX Police (server): F6 actions, cloakroom, armory, vehicles, road
-- objects, gunshot alerts. The jail is in server/jail.lua. Uses only RLX's
-- public API (and rlx_dispatch, rlx_billing, rlx_vehiclekeys when they run).

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Fines and seized money.",
  items = "Searches, equipment and badges.",
  characters = "Duty, uniforms, licenses and prison.",
  players = "Handcuffs, escort and prison.",
  societies = "The police cash the fines.",
  stashes = "Opens the evidence and the locker.",
  vehicles = "Brings out the police vehicles.",
})

T = RLX.Translator(Locales)
Police = { cuffed = {}, escort = {} } -- escort[target] = officer
local C = PoliceConfig
local JOB = C.job

function Police.notify(src, text, kind, ms) RLX.Notify(src, text, kind or "info", ms) end
local notify = Police.notify

-- An LS:MP function of a recent server, or nil.
function Police.lsmpFn(name)
  local ok, f = pcall(function() return lsmp[name] end)
  return ok and type(f) == "function" and f or nil
end

-- The player on duty in the police, or nil.
function Police.officer(src)
  local x = RLX.GetPlayer(src)
  if not x or x.job.name ~= JOB or not x.job.onDuty then return nil end
  return x
end
local officer = Police.officer

RLX.ProtectState("police:")

---------------------------------------------------------------------------
-- Cuffs and escort
---------------------------------------------------------------------------

function Police.stopEscort(target)
  local by = Police.escort[target]
  if not by then return end
  Police.escort[target] = nil
  lsmp.emitClient(target, "rlx_police:escort", nil)
  return by
end

function Police.setCuffed(target, state, by)
  state = state == true
  Police.cuffed[target] = state or nil
  if not state then Police.stopEscort(target) end
  RLX.SetPlayerState(target, "police:cuffed", state or nil)
  lsmp.emitClient(target, "rlx_police:cuffed", state)
  lsmp.emit("rlx_police:cuffed", target, state, by)
end

RLX.RegisterJobAction({
  id = "cuff", label = T("cuff"), description = T("cuff_desc"),
  job = JOB, target = "player", distance = 2.0, order = 10,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  local state = not Police.cuffed[target]
  -- Cuffing needs handcuffs on you (PoliceConfig.cuffItem); taking them off does not.
  local x = RLX.GetPlayer(source)
  if state and C.cuffItem and x and x.getItemCount(C.cuffItem) < 1 then return notify(source, T("need_cuffs"), "error") end
  -- Cuffing: both play the paired arrest together (LS:MP synchronized scene,
  -- the same for everyone around), then the cuffs. Otherwise a simple animation.
  local scene = state and C.cuffScene ~= false and not t.isDead() and RLX.PlaySyncScene({
    participants = {
      { source = target, dict = "mp_arrest_paired", clip = "crook_p2_back_left" },
      { source = source, dict = "mp_arrest_paired", clip = "cop_p2_back_left" },
    },
    heading = (RLX.GetPlayerCoords(target) or {}).heading or 0.0, durationMs = 3600,
  })
  if scene then lsmp.wait(3500) else RLX.PlayPlayerAnim(source, "mp_arresting", "a_uncuff", { flag = 48, duration = 2500 }) end
  t = RLX.GetPlayer(target)
  if not t or not officer(source) then return end
  Police.setCuffed(target, state, source)
  notify(source, state and T("now_cuffed", t.name) or T("now_free", t.name), "success")
  notify(target, state and T("you_cuffed") or T("you_uncuffed"), "warning")
end)

RLX.RegisterJobAction({
  id = "escort", label = T("escort"), description = T("escort_desc"),
  job = JOB, target = "player", distance = 2.5, order = 11,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  if Police.escort[target] then
    Police.stopEscort(target)
    return notify(source, T("escort_off", t.name), "info")
  end
  if not Police.cuffed[target] and not t.isDead() then return notify(source, T("not_cuffed"), "error") end
  Police.escort[target] = source
  lsmp.emitClient(target, "rlx_police:escort", source)
  notify(source, T("escort_on", t.name), "success")
end)

local function freeSeat(veh)
  local get = Police.lsmpFn("getPedInVehicleSeat")
  for _, seat in ipairs({ 2, 3, 1 }) do
    local ok, ped = pcall(function() return get and get(veh, seat) end)
    if not get or (ok and not ped) then return seat end
  end
  return nil
end

-- Puts a player in the back of the closest vehicle (server setter, or their game).
function Police.putIn(source, target)
  local coords = RLX.GetPlayerCoords(source)
  local veh = coords and RLX.GetClosestVehicle(coords, 6.0)
  if not veh then return notify(source, T("no_vehicle"), "error") end
  local seat = freeSeat(veh)
  if not seat then return notify(source, T("no_seat"), "error") end
  Police.stopEscort(target)
  local put, ped = Police.lsmpFn("setPedIntoVehicle"), lsmp.getPlayerPed(target)
  if not (put and ped and put(ped, veh, seat)) then lsmp.emitClient(target, "rlx_police:seat", veh, seat) end
  return true
end

function Police.takeOut(target)
  local ped = lsmp.getPlayerPed(target)
  local veh = ped and lsmp.getVehiclePedIsIn(ped)
  if not veh then return false end
  local leave = Police.lsmpFn("taskLeaveVehicle")
  if not (leave and leave(ped, veh, { flags = 16 })) then lsmp.emitClient(target, "rlx_police:leave") end
  return true
end

RLX.RegisterJobAction({
  id = "put_in", label = T("put_in"), description = T("put_in_desc"),
  job = JOB, target = "player", distance = 3.0, order = 12,
}, function(source, target) Police.putIn(source, target) end)

RLX.RegisterJobAction({
  id = "take_out", label = T("take_out"), description = T("take_out_desc"),
  job = JOB, target = "player", distance = 4.0, order = 13,
}, function(source, target)
  if not Police.takeOut(target) then notify(source, T("not_in_vehicle"), "error") end
end)

-- The escort ends when the officer goes away, dies or leaves.
local function endEscortsBy(officerSrc)
  for target, by in pairs(Police.escort) do
    if by == officerSrc then Police.stopEscort(target) end
  end
end
RLX.On("playerDied", function(src) endEscortsBy(src); Police.stopEscort(src) end)
lsmp.on("playerLeave", function(src)
  endEscortsBy(src)
  Police.escort[src], Police.cuffed[src] = nil, nil
end)
RLX.On("dutyChanged", function(src, on) if not on then endEscortsBy(src) end end)

---------------------------------------------------------------------------
-- Search and seize
---------------------------------------------------------------------------

local function seizeItem(source, x, t, it)
  local n = 1
  if it.count > 1 then
    local a = RLX.Input(source, { title = it.label, fields = { { name = "count", label = T("seize_count"), type = "number", default = it.count, min = 1, max = it.count, required = true } } })
    n = a and math.tointeger(tonumber(a.count))
    if not n or n < 1 then return end
  end
  -- That very stack, by its number (uid): since the menu opened, the person may have
  -- moved or used things, and its place in the list may be another item's.
  -- Without a number (another inventory): the same item, count and metadata.
  local have = 0
  if it.uid then
    for _, st in ipairs(t.getInventory() or {}) do if st.uid == it.uid then have = st.count end end
  else
    have = (t.getItemCount(it.name)) or 0
  end
  n = math.min(n, have)
  if n < 1 then return end
  if not x.canCarryItem(it.name, n, it.metadata) then return notify(source, T("too_heavy"), "error") end
  local ok, why = RLX.Transaction(function(tx) tx.moveItem(t.source, source, it.name, n, it.uid or it.metadata) end)
  if not ok then return notify(source, why or "?", "error") end
  notify(source, T("seized", it.label, n), "success")
  notify(t.source, T("seized_target", it.label, n), "warning")
  RLX.Log("police", "Seizure", ("%s seized %s x%d from %s"):format(x.name, it.name, n, t.name), "info")
end

local function search(source, target)
  local x, t = officer(source), RLX.GetPlayer(target)
  if not x or not t then return end
  if C.searchNeedsConsent and not Police.cuffed[target] and not t.isDead() then
    if not RLX.Confirm(target, { title = T("search"), text = T("search_ask", x.name) }) then return notify(source, T("search_refused"), "error") end
  end
  while true do
    x, t = officer(source), RLX.GetPlayer(target)
    if not x or not t then return end
    local items, what = {}, {}
    local function add(item, v) items[#items + 1] = item; what[#items] = v; item.value = #items end
    for _, acc in ipairs({ { "money", T("cash") }, { "black_money", T("dirty") } }) do
      local n = t.getAccountMoney(acc[1]) or 0
      if n > 0 then add({ label = acc[2], rightLabel = n .. " $" }, { kind = "money", account = acc[1], amount = n, label = acc[2] }) end
    end
    -- Weapons as items (Config.Weapons.mode = "items"): already in the inventory below.
    local weaponsAsItems = (RLX.GetConfig("Weapons") or {}).mode == "items"
    for _, w in ipairs(weaponsAsItems and {} or (t.getLoadout() or {})) do
      local label = tostring(w.label or w.name):gsub("^WEAPON_", "")
      add({ label = T("weapon") .. " : " .. label, rightLabel = T("ammo", w.ammo or 0) }, { kind = "weapon", name = w.name, ammo = w.ammo or 0, label = label })
    end
    for _, it in ipairs(t.getInventory() or {}) do
      add({ label = it.label, rightLabel = "x" .. it.count }, { kind = "item", item = it })
    end
    if #items == 0 then return notify(source, T("search_empty"), "info") end
    local index = RLX.OpenMenu(source, { title = T("search_title", t.name), subtitle = T("seize"), items = items })
    local v = index and what[index]
    if not v then return end
    x, t = officer(source), RLX.GetPlayer(target)
    if not x or not t then return end
    if v.kind == "item" then
      seizeItem(source, x, t, v.item)
    elseif v.kind == "weapon" then
      -- (Weapons that are not items.) The rounds left now, not those of when the menu opened.
      local ammo = (t.getWeaponAmmo(v.name)) or 0
      if t.removeWeapon(v.name) then
        local ok, why = x.addWeapon(v.name, ammo)
        if ok then
          notify(source, T("seized", v.label, 1), "success")
          notify(target, T("seized_target", v.label, 1), "warning")
        else
          -- The officer cannot have it: it stays with the person.
          t.addWeapon(v.name, ammo)
          notify(source, why or "?", "error")
        end
      end
    elseif v.kind == "money" then
      local n = math.min(v.amount, (t.getAccountMoney(v.account)) or 0)
      if n > 0 then
        local ok, why = RLX.Transaction(function(tx)
          tx.removeAccountMoney(target, v.account, n, "police:seize")
          tx.addAccountMoney(source, v.account, n, "police:seize")
        end)
        if ok then
          notify(source, T("seized", v.label, n .. " $"), "success")
          notify(target, T("seized_target", v.label, n .. " $"), "warning")
        else notify(source, why or "?", "error") end
      end
    end
  end
end

RLX.RegisterJobAction({
  id = "search", label = T("search"), description = T("search_desc"),
  job = JOB, target = "player", distance = 2.0, order = 20,
}, search)

---------------------------------------------------------------------------
-- Fines
---------------------------------------------------------------------------

-- Through rlx_billing (a bill paid by the person), or taken at once.
function Police.fine(source, target, amount, reason)
  local x, t = officer(source), RLX.GetPlayer(target)
  if not x or not t then return false end
  amount = math.tointeger(amount)
  if not amount or amount < 1 or amount > C.maxFine then return false end
  local ok, sent = pcall(lsmp.call, "rlx_billing:send", target, amount, reason, JOB, source)
  if not (ok and sent) then
    -- (Company accounts can be turned off: the fine is then paid to nobody.)
    local company = RLX.GetSocietyMoney(JOB) ~= nil
    local paid, why = RLX.Transaction(function(tx)
      tx.removeAccountMoney(target, "bank", amount, "fine:" .. JOB)
      if company then tx.addSocietyMoney(JOB, amount, "fine:" .. t.citizenid) end
    end)
    if not paid then
      local poor = RLX.GetLastError() == "not_enough_money"
      notify(source, poor and T("fine_no_money") or why or "?", "error")
      return false
    end
    notify(target, T("fine_paid", amount, reason), "warning", 8000)
  end
  notify(source, T("fine_sent", amount, t.name), "success")
  RLX.Log("police", "Fine", ("%s fined %s %d $ (%s)"):format(x.name, t.name, amount, reason), "info")
  return true
end

RLX.RegisterJobAction({
  id = "fine", label = T("fine"), description = T("fine_desc"),
  job = JOB, target = "player", distance = 3.0, order = 30,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  local items = {}
  for i, f in ipairs(C.fines) do items[i] = { label = f.label, rightLabel = f.amount .. " $", value = i } end
  items[#items + 1] = { label = T("fine_custom"), value = "custom" }
  local v = RLX.OpenMenu(source, { title = T("fine_title", t.name), items = items })
  if not v then return end
  local amount, reason
  if v == "custom" then
    local a = RLX.Input(source, { title = T("fine_title", t.name), fields = {
      { name = "amount", label = T("fine_amount"), type = "number", min = 1, max = C.maxFine, required = true },
      { name = "reason", label = T("fine_reason"), type = "text", required = true },
    } })
    if not a then return end
    amount, reason = math.tointeger(tonumber(a.amount)), tostring(a.reason or ""):sub(1, 80)
  else
    local f = C.fines[v]
    if not f then return end
    amount, reason = f.amount, f.label
  end
  Police.fine(source, target, amount, reason)
end)

---------------------------------------------------------------------------
-- ID card, licenses
---------------------------------------------------------------------------

RLX.RegisterJobAction({
  id = "idcard", label = T("idcard"), description = T("idcard_desc"),
  job = JOB, target = "player", distance = 3.0, order = 40,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  RLX.ShowCard(source, {
    title = t.firstname .. " " .. t.lastname, subtitle = T("card_title"),
    photo = RLX.GetCharacterPhoto(t.citizenid),
    fields = {
      { label = T("card_born"), value = t.dob or "?" },
      { label = T("card_citizen"), value = t.citizenid },
      { label = T("card_job"), value = t.job.label .. " — " .. t.job.grade_label },
    },
    duration = 9000,
  })
end)

RLX.RegisterJobAction({
  id = "licenses", label = T("licenses"), description = T("licenses_desc"),
  job = JOB, target = "player", distance = 3.0, order = 41,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  local list = t.getLicenses() or {}
  if #list == 0 then return notify(source, T("no_licenses"), "info") end
  local items = {}
  for i, l in ipairs(list) do items[i] = { label = l.label, value = i } end
  local i = RLX.OpenMenu(source, { title = T("licenses"), subtitle = t.name, items = items })
  local l = i and list[i]
  if not l or not RLX.Confirm(source, { title = T("licenses"), text = T("license_revoke", l.label) }) then return end
  t = RLX.GetPlayer(target)
  if not officer(source) or not t then return end
  if t.removeLicense(l.name) then
    notify(source, T("license_revoked", l.label), "success")
    notify(target, T("license_revoked_target", l.label), "warning", 8000)
  end
end)

---------------------------------------------------------------------------
-- Vehicles: info, unlock
---------------------------------------------------------------------------

RLX.RegisterJobAction({
  id = "vehinfo", label = T("vehinfo"), description = T("vehinfo_desc"),
  job = JOB, target = "vehicle", distance = 5.0, order = 50,
}, function(source, netId)
  local plate = RLX.GetVehiclePlate(netId)
  local v = plate and RLX.GetVehicle(plate)
  local owner = T("veh_none")
  if v and v.owner then
    local c = RLX.GetCharacter(v.owner)
    owner = c and (c.firstname .. " " .. c.lastname) or T("veh_unknown")
  end
  notify(source, T("veh_info", plate or "—", v and v.model or T("veh_unknown"), owner), "info", 9000)
end)

RLX.RegisterJobAction({
  id = "unlock", label = T("unlock"), description = T("unlock_desc"),
  job = JOB, target = "vehicle", distance = 3.0, order = 51,
}, function(source, netId)
  if not RLX.ProgressBar(source, { label = T("unlocking"), duration = 6000, anim = { dict = "anim@amb@clubhouse@tutorial@bkr_tut_ig3@", clip = "machinic_loop_mechandplayer" } }) then return end
  if not officer(source) or not lsmp.entityExists(netId) then return end
  local ok, done = pcall(lsmp.call, "rlx_vehiclekeys:setLocked", netId, false)
  if not (ok and done) then
    local set = Police.lsmpFn("setVehicleDoorsLocked")
    if set then set(netId, 1) end
  end
  notify(source, T("unlocked"), "success")
end)

---------------------------------------------------------------------------
-- Road objects: placed by the officer's game (RLX.PlaceObject), kept for all.
---------------------------------------------------------------------------

local placed = {} -- [propId] = citizenid

local function countOf(cid)
  local n = 0
  for _, owner in pairs(placed) do if owner == cid then n = n + 1 end end
  return n
end

local function objectByModel(model)
  for _, o in ipairs(C.objects) do if o.model == model then return o end end
end

RLX.RegisterJobAction({
  id = "objects", label = T("objects"), description = T("objects_desc"),
  job = JOB, order = 60,
}, function(source)
  local items = {}
  for i, o in ipairs(C.objects) do items[i] = { label = T("place", o.label), value = o.model } end
  items[#items + 1] = { label = T("remove_obj"), value = "remove" }
  local v = RLX.OpenMenu(source, { title = T("objects"), items = items })
  local x = officer(source)
  if not v or not x then return end
  if v == "remove" then
    local coords = RLX.GetPlayerCoords(source)
    for _, id in ipairs(coords and RLX.GetPropsInRadius(coords, 4.0) or {}) do
      if placed[id] then
        placed[id] = nil
        RLX.RemoveProp(id)
        return notify(source, T("removed"), "success")
      end
    end
    return notify(source, T("no_object"), "error")
  end
  if countOf(x.citizenid) >= C.maxObjects then return notify(source, T("too_many", C.maxObjects), "error") end
  lsmp.emitClient(source, "rlx_police:place", v)
end)

-- The officer's game says where the ghost stood.
RLX.RegisterNetEvent("rlx_police:placed", { rate = 2, job = JOB, onDuty = true }, function(source, model, spot)
  local x = officer(source)
  local o = objectByModel(model)
  if not x or not o or type(spot) ~= "table" or type(spot.coords) ~= "table" then return end
  local me = RLX.GetPlayerCoords(source)
  local c = spot.coords
  if not me or not tonumber(c.x) or ((me.x - c.x) ^ 2 + (me.y - c.y) ^ 2 + (me.z - c.z) ^ 2) > 12.0 ^ 2 then return notify(source, T("too_far"), "error") end
  if countOf(x.citizenid) >= C.maxObjects then return notify(source, T("too_many", C.maxObjects), "error") end
  local id = RLX.AddProp({ model = o.model, coords = c, rotation = spot.rotation, heading = spot.heading, noOffset = spot.noOffset == true, data = { police = true, by = x.citizenid } })
  if id then
    placed[id] = x.citizenid
    notify(source, T("placed"), "success")
  end
end)

---------------------------------------------------------------------------
-- Gunshots heard: an alert for the police.
---------------------------------------------------------------------------

if C.shots.enabled then
  RLX.RegisterNetEvent("rlx_police:shots", { rate = 1 }, function(source)
    local x = RLX.GetPlayer(source)
    if not x or (x.job.name == JOB and x.job.onDuty) then return end
    if not RLX.Cooldown(source, "police:shots", C.shots.cooldown * 1000) then return end
    if math.random(1, 100) > (C.shots.chance or 100) then return end
    local c = RLX.GetPlayerCoords(source)
    if not c then return end
    -- An area around the shooter, not their exact place.
    local r = math.max(1, math.floor((C.shots.radius or 90.0) * 0.5))
    local center = { x = c.x + math.random(-r, r), y = c.y + math.random(-r, r), z = c.z }
    local def = { job = JOB, title = T("shots_title"), text = T("shots_text"), coords = center, radius = C.shots.radius, sprite = 110, color = 1, duration = 180, code = "10-71", icon = "shots" }
    local ok, id = pcall(lsmp.call, "rlx_dispatch:send", def)
    if not (ok and id) then RLX.NotifyJob(JOB, T("shots_title") .. " — " .. T("shots_text"), "warning", true, 8000) end
  end)
end

---------------------------------------------------------------------------
-- Cloakroom, armory, vehicles
---------------------------------------------------------------------------

-- The uniform: set by the server for everyone (RLX.SetOutfit), not saved;
-- RLX.ResetOutfit puts the character's own clothes back.
local function wearUniform(src, x)
  local outfit = C.outfits[x.sex == "f" and "f" or "m"]
  if outfit then RLX.SetOutfit(src, outfit) end
end

RLX.AddPoint({
  id = "police_cloakroom", coords = PoliceStation.cloakroom, radius = 1.5, text = T("cloakroom_help"), job = JOB, onFoot = true,
  marker = { type = 20, size = { x = 0.5, y = 0.5, z = 0.5 }, color = { r = 61, g = 139, b = 255, a = 170 }, rotate = true, offsetZ = 0.0 },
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

local function isServiceWeapon(name)
  for _, a in ipairs(C.armory) do if a.weapon == name then return true end end
  return false
end

RLX.AddPoint({
  id = "police_armory", coords = PoliceStation.armory, radius = 1.5, text = T("armory_help"), job = JOB, onDuty = true, onFoot = true,
  marker = { type = 20, size = { x = 0.5, y = 0.5, z = 0.5 }, color = { r = 255, g = 176, b = 32, a = 170 }, rotate = true, offsetZ = 0.0 },
}, function(source, action)
  if action ~= "press" then return end
  while true do
    local x = officer(source)
    if not x then return notify(source, T("off_duty"), "error") end
    local items = {}
    for i, a in ipairs(C.armory) do
      local has = x.hasWeapon(a.weapon)
      items[#items + 1] = { label = a.label or (a.weapon:gsub("^WEAPON_", "")), rightLabel = has and "✔" or T("take"), value = i, disabled = has or x.job.grade < (a.grade or 0) }
    end
    -- Equipment as items: handcuffs, a bulletproof vest, the badge.
    for i, e in ipairs(C.equipment or {}) do
      items[#items + 1] = { label = (RLX.GetItem(e.item) or {}).label or e.item, rightLabel = "x" .. x.getItemCount(e.item), value = "eq:" .. i,
        disabled = x.job.grade < (e.grade or 0) or x.getItemCount(e.item) >= (e.max or 1) }
    end
    if C.badge and RLX.IsModuleEnabled("documents") then items[#items + 1] = { label = T("badge"), value = "badge" } end
    items[#items + 1] = { label = T("give_back"), value = "back" }
    if RLX.IsModuleEnabled("stashes") then items[#items + 1] = { label = T("stash"), value = "stash" } end
    local v = RLX.OpenMenu(source, { title = T("armory"), subtitle = x.job.label, items = items })
    x = officer(source)
    if not v or not x then return end
    local eq = type(v) == "string" and C.equipment and C.equipment[tonumber(v:match("^eq:(%d+)$") or 0)]
    if eq then
      if x.job.grade >= (eq.grade or 0) and x.getItemCount(eq.item) < (eq.max or 1) then
        local ok, why = x.addItem(eq.item, 1)
        notify(source, ok and T("equipment_taken") or why or "?", ok and "success" or "error")
      end
    elseif v == "badge" then
      local ok, why = RLX.IssueBadge(source)
      notify(source, ok and T("badge_taken") or (why or "?"), ok and "success" or "error")
    elseif v == "back" then
      for _, w in ipairs(x.getLoadout() or {}) do if isServiceWeapon(w.name) then x.removeWeapon(w.name) end end
      notify(source, T("weapons_back"), "success")
    elseif v == "stash" then
      local ok, why = RLX.OpenStash(source, "society:" .. JOB)
      if not ok then notify(source, why or "?", "error") end
      return
    else
      local a = C.armory[v]
      if a and x.job.grade >= (a.grade or 0) and not x.hasWeapon(a.weapon) then
        local ok, why = x.addWeapon(a.weapon, a.ammo or 0)
        notify(source, ok and T("weapon_taken") or why or "?", ok and "success" or "error")
      end
    end
  end
end)

local spawned = {} -- [netId] = citizenid

RLX.AddPoint({
  id = "police_garage", coords = PoliceStation.garage, radius = 2.0, text = T("garage_help"), job = JOB, onDuty = true,
  marker = { type = 36, size = { x = 0.8, y = 0.8, z = 0.8 }, color = { r = 61, g = 139, b = 255, a = 170 }, rotate = true, offsetZ = 0.0 },
}, function(source, action)
  if action ~= "press" then return end
  local x = officer(source)
  if not x then return notify(source, T("off_duty"), "error") end
  local items = {}
  for i, v in ipairs(C.vehicles) do items[#items + 1] = { label = v.label, value = i, disabled = x.job.grade < (v.grade or 0) } end
  items[#items + 1] = { label = T("store"), value = "store" }
  local choice = RLX.OpenMenu(source, { title = T("garage"), subtitle = x.job.label, items = items })
  x = officer(source)
  if not choice or not x then return end
  if choice == "store" then
    local coords = RLX.GetPlayerCoords(source)
    local ped = lsmp.getPlayerPed(source)
    local inside = ped and lsmp.getVehiclePedIsIn(ped)
    for _, netId in ipairs(inside and { inside } or (coords and RLX.GetVehiclesInRadius(coords, 12.0)) or {}) do
      if spawned[netId] then
        spawned[netId] = nil
        lsmp.deleteEntity(netId)
        return notify(source, T("stored"), "success")
      end
    end
    return notify(source, T("nothing_to_store"), "error")
  end
  local v = C.vehicles[choice]
  if not v or x.job.grade < (v.grade or 0) then return end
  local spot = PoliceStation.vehicleSpawn
  if not RLX.IsSpotFree(spot, 3.0) then return notify(source, T("spot_taken"), "error") end
  local plate = (C.platePrefix or "LSPD") .. tostring(math.random(1000, 9999))
  local netId, err = RLX.SpawnVehicle(v.model, spot, { owner = source, warp = true, plate = plate, props = { plate = plate } })
  if not netId then return notify(source, T("spawn_failed", tostring(err)), "error") end
  spawned[netId] = x.citizenid
  pcall(lsmp.call, "rlx_vehiclekeys:give", source, plate)
  notify(source, T("spawned", v.label), "success")
end)

RLX.AddBlip({ id = "police_station", coords = PoliceStation.blip.coords, sprite = PoliceStation.blip.sprite, color = PoliceStation.blip.color, label = PoliceStation.blip.label, shortRange = true })

---------------------------------------------------------------------------
-- API for the other server resources
---------------------------------------------------------------------------

lsmp.onCall("rlx_police:isCuffed", function(caller, src)
  if caller ~= nil then return nil end
  return Police.cuffed[math.tointeger(src) or -1] == true
end)
