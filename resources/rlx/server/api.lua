-- RLX: what the framework offers to other resources and to clients.
--
-- Other server resources: copy lib/rlx.lua into your resource and
-- use RLX.GetPlayer(source).addMoney(100)... (see README.md).
-- Every F.xxx function below is called RLX.Xxx(...) from another
-- resource, even if its copy of the lib does not know it.
-- Under the hood, two paths:
--   * Lua: local event "rlx:req" (served right away between Lua
--     resources), answer on "rlx:res:<resource>";
--   * JavaScript or other: lsmp.call("rlx:api", "<resource>", "<function>", args).
-- Arguments travel packed by Util.pack (table with text keys).
--
-- FROZEN PROTOCOL: the copies of lib/rlx.lua in other resources
-- depend on what follows. Never change it, only extend it:
--   request: lsmp.emit("rlx:req", resource, id, function, { n, a1, a2... })
--   answer: lsmp.emit("rlx:res:" .. resource, id, { ok, r1, r2 } | { ok = false, err })
--   hooks: "rlx:hook:<name>" (id, data) -> "rlx:hookResult" (id, { cancel, reason } | { data })
--   methods: "rlx:method:<name>" (id, source, args) -> "rlx:methodResult" (id, { ok, res } | { ok = false, err })
--   points : "rlx:point:<resource>:<id>" (source, action) on the server, (action) on the client
--   items   : "rlx:useItem:<name>" (source, stack)
--   test    : "rlx:probe" -> "rlx:probeAck" (resource, version)
-- Functions can be added to API.fns, never renamed or
-- removed: an old copy of the lib may still call them.

-- API.fns is opened by server/identity.lua.
local F = API.fns

-- Internal player methods another resource must not call.
local PRIVATE = {
  sync = true, markDirty = true, updatePublicMeta = true, clearPublicMeta = true,
  inventoryChanged = true, rawInventory = true, new = true, save = true, flush = true,
}

local function player(src)
  local P = Players[Util.toInt(src) or -1]
  return P
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------

-- Is a character in game for this player?
F.isLoaded = function(_, src) return player(src) ~= nil end
F.getPlayer = function(_, src) local P = player(src); return P and P:summary() or nil end

F.getPlayers = function()
  local out = {}
  for _, P in pairs(Players) do out[#out + 1] = P:summary() end
  table.sort(out, function(a, b) return a.source < b.source end)
  return out
end

F.getPlayerCount = function() local n = 0 for _ in pairs(Players) do n = n + 1 end return n end
F.getPlayerFromCitizenId = function(_, cid) return PlayerByCitizen[cid] end
F.getPlayerFromCharId = function(_, id) return PlayerByChar[Util.toInt(id) or -1] end

F.getPlayersByJob = function(_, job, onDutyOnly)
  local out = {}
  for src, P in pairs(Players) do
    if P.job == job and (not onDutyOnly or P.onDuty) then out[#out + 1] = src end
  end
  table.sort(out)
  return out
end

F.getPlayersByGang = function(_, gang)
  local out = {}
  for src, P in pairs(Players) do if P.gang == gang then out[#out + 1] = src end end
  table.sort(out)
  return out
end

-- How many players on duty per job: { police = 3, ambulance = 1 }.
F.getDutyCounts = function()
  local out = {}
  for _, P in pairs(Players) do
    if P.onDuty then out[P.job] = (out[P.job] or 0) + 1 end
  end
  return out
end

-- The loaded player closest to a position (server).
F.getClosestPlayer = function(_, coords, maxDistance, exclude)
  if not Util.isVec(coords) then return nil end
  local best, bestD
  for src in pairs(Players) do
    if src ~= exclude then
      local ped = lsmp.getPlayerPed(src)
      local c = ped and lsmp.getEntityCoords(ped)
      local d = c and Util.distance(c, coords)
      if d and (not maxDistance or d <= maxDistance) and (not bestD or d < bestD) then best, bestD = src, d end
    end
  end
  return best, bestD
end

-- The vehicle closest to a position (server): netId or nil.
F.getClosestVehicle = function(_, coords, maxDistance, dimension)
  return Util.closestEntity(coords, { types = { "vehicle" }, maxRadius = Util.toNumber(maxDistance) or 5.0, dimension = dimension })
end

-- The entities around a position: RLX.GetEntitiesInRadius(coords, 10.0, { types = { "vehicle" } }).
F.getEntitiesInRadius = function(_, coords, radius, opts)
  return Util.entitiesInRadius(coords, Util.toNumber(radius) or 5.0, type(opts) == "table" and opts or nil)
end

-- The loaded players around a position: { { source, distance }, ... }, closest first.
F.getPlayersInRadius = function(_, coords, radius, exclude)
  if not Util.isVec(coords) then return {} end
  radius = Util.toNumber(radius) or 5.0
  local out = {}
  for src in pairs(Players) do
    if src ~= exclude then
      local ped = lsmp.getPlayerPed(src)
      local c = ped and lsmp.getEntityCoords(ped)
      local d = c and Util.distance(c, coords)
      if d and d <= radius then out[#out + 1] = { source = src, distance = d } end
    end
  end
  table.sort(out, function(a, b) return a.distance < b.distance end)
  return out
end

-- The vehicles around a position (netIds), closest first.
F.getVehiclesInRadius = function(_, coords, radius, dimension)
  if not Util.isVec(coords) then return {} end
  local list = Util.entitiesInRadius(coords, Util.toNumber(radius) or 10.0, { types = { "vehicle" }, dimension = dimension })
  table.sort(list, function(a, b)
    return Util.distance(lsmp.getEntityCoords(a) or coords, coords) < Util.distance(lsmp.getEntityCoords(b) or coords, coords)
  end)
  return list
end

-- Anti-spam: RLX.Cooldown(source, "robbery", 600000) -> true (and it starts again
-- for 10 min), or false and the remaining time in ms. source = nil: for the whole server.
local cooldowns = {}
F.cooldown = function(_, src, key, ms)
  local k = tostring(src or "*") .. ":" .. tostring(key)
  local now = lsmp.getTickCount()
  local untilMs = cooldowns[k]
  if untilMs and untilMs > now then return false, untilMs - now end
  cooldowns[k] = now + math.max(0, Util.toInt(ms) or 0)
  return true
end
F.resetCooldown = function(_, src, key) cooldowns[tostring(src or "*") .. ":" .. tostring(key)] = nil; return true end
lsmp.on("playerLeave", function(src)
  local prefix = tostring(src) .. ":"
  for k in pairs(cooldowns) do if k:sub(1, #prefix) == prefix then cooldowns[k] = nil end end
end)

-- Is a spawn spot free (no vehicle within `radius` m)?
F.isSpotFree = function(_, coords, radius, dimension)
  return Util.closestEntity(coords, { types = { "vehicle" }, maxRadius = Util.toNumber(radius) or 3.0, dimension = dimension }) == nil
end

-- A player method: ("player", source, "addMoney", 100, "salary").
F.player = function(_, src, method, ...)
  local P = player(src)
  if not P then return nil, "player not loaded: " .. tostring(src) end
  if type(method) ~= "string" or PRIVATE[method] or type(Player[method]) ~= "function" then
    return nil, "unknown method: " .. tostring(method)
  end
  return Player[method](P, ...)
end

-- Fields read live by lib/rlx.lua (xPlayer.job.name, xPlayer.accounts...).
F.playerField = function(_, src, field)
  local P = player(src)
  if not P then return nil end
  if field == "job" then return P:getJob() end
  if field == "gang" then return P:getGang() end
  if field == "accounts" then return P:getAccounts() end
  if field == "inventory" then return P:getInventory() end
  if field == "metadata" then return P:getMeta() end
  if field == "name" then return P:getName() end
  if field == "coords" then return P:getCoords() end
  if field == "group" then return P:getGroup() end
  if field == "maxWeight" then return P.maxWeight end
  if field == "loadout" then return P:getLoadout() end
  if field == "licenses" then return P:getLicenses() end
  if field == "statuses" then return P:getStatuses() end
  if field == "vars" then return P:get() end
  if field == "firstname" or field == "lastname" or field == "dob" or field == "sex" or field == "height" then return P[field] end
  return nil
end

F.savePlayer = function(_, src)
  local P = player(src)
  if not P then return false end
  return P:flush()
end

F.saveAll = function() return Core.saveAll(true) end
-- Sends the player back to the character screen (saved first).
F.logout = function(_, src) return Characters.logout(Util.toInt(src)) end
-- Brings a dead player back where they are.
F.revive = function(_, src) return Core.revive(Util.toInt(src)) end
-- Delay before respawning at the hospital: RLX.SetRespawnDelay(300) for every
-- next death (nil: back to Config.Death.respawnSeconds), or
-- RLX.SetRespawnDelay(300, source) for this player's current death.
F.setRespawnDelay = function(_, seconds, src) return Core.setRespawnDelay(seconds, Util.toInt(src)) end
-- { dead, since (s), respawnIn (s), killer } or nil (not loaded).
F.getDeathInfo = function(_, src) return Core.deathInfo(Util.toInt(src)) end

-- RLX.Notify(source, text, kind, ms), or RLX.Notify(source, { title, text, kind, duration, icon }).
local function noteText(text)
  if type(text) ~= "table" then return tostring(text) end
  return { title = text.title and tostring(text.title):sub(1, 80) or nil, text = tostring(text.text or text.description or ""):sub(1, 400),
    kind = text.kind or text.type, duration = Util.toInt(text.duration), icon = type(text.icon) == "string" and text.icon:sub(1, 24) or nil }
end

F.notify = function(_, src, text, kind, ms)
  lsmp.emitClient(Util.toInt(src), "rlx:notify", noteText(text), kind and tostring(kind) or "info", Util.toInt(ms))
  return true
end

-- Notification to everyone (or to the players of a job).
F.notifyAll = function(_, text, kind, ms, job)
  for src, P in pairs(Players) do
    if not job or P.job == job then
      lsmp.emitClient(src, "rlx:notify", noteText(text), kind and tostring(kind) or "info", Util.toInt(ms))
    end
  end
  return true
end

-- A framework text in the server's language (shared/locales.lua): used by lib/rlx.lua.
F.translate = function(_, key, ...) return L(tostring(key), ...) end

F.hasPermission = function(_, src, perm) return lsmp.perms.has(Util.toInt(src), tostring(perm)) end

-- The players of a job (on duty only if onDutyOnly): police alert, EMS call...
F.notifyJob = function(_, job, text, kind, onDutyOnly, ms)
  local n = 0
  for src, P in pairs(Players) do
    if P.job == job and (not onDutyOnly or P.onDuty) then
      lsmp.emitClient(src, "rlx:notify", noteText(text), kind and tostring(kind) or "info", Util.toInt(ms))
      n = n + 1
    end
  end
  return n
end

---------------------------------------------------------------------------
-- The player in the world, from the server (LS:MP 0.6.9 setters, otherwise
-- the player's client does it)
---------------------------------------------------------------------------

local function pedOf(src)
  src = Util.toInt(src)
  return src and lsmp.playerExists(src) and lsmp.getPlayerPed(src) or nil, src
end

-- { x, y, z, heading } of the player, or nil.
F.getPlayerCoords = function(_, src)
  local ped = pedOf(src)
  local c = ped and lsmp.getEntityCoords(ped)
  if not c then return nil end
  local okH, h = pcall(function() return Util.api("getEntityHeading") and lsmp.getEntityHeading(ped) end)
  return { x = c.x, y = c.y, z = c.z, heading = okH and Util.toNumber(h) or nil }
end

-- The vehicle a player is in: netId and seat (0 = driver), or nil on foot.
F.getPlayerVehicle = function(_, src)
  local ped = pedOf(src)
  local get = Util.api("getVehiclePedIsIn")
  if not ped or not get then return nil end
  local ok, veh = pcall(get, ped)
  if not ok or not veh or veh == 0 then return nil end
  local seatOf = Util.api("getPedInVehicleSeat")
  if seatOf then
    for seat = 0, 15 do
      local okS, p = pcall(seatOf, veh, seat)
      if okS and p == ped then return veh, seat end
    end
  end
  return veh, nil
end

-- Move a player. opts: heading, keepVehicle (with their vehicle), findGround.
F.setPlayerCoords = function(_, src, coords, opts)
  local ped, id = pedOf(src)
  local pos = Util.vec(coords)
  if not ped or not pos then return false end
  opts = type(opts) == "table" and opts or {}
  local heading = Util.toNumber(opts.heading) or Util.toNumber(Util.field(coords, "heading"))
  local hooked, why = Hooks.run("teleport", { source = id, coords = { x = pos.x, y = pos.y, z = pos.z }, heading = heading })
  if not hooked then return false, why or E("refused") end
  pos = Util.vec(hooked.coords) or pos
  heading = Util.toNumber(hooked.heading) or heading
  -- The move made for players (LS:MP): anywhere on the map, heading and vehicle included.
  local move = Util.api("setPlayerWorldPosition")
  if move and not opts.findGround then
    local ok, done = pcall(move, id, pos, { heading = heading and ((heading + 0.0) % 360.0) or nil, keepVehicle = opts.keepVehicle == true })
    if ok and done then return true end
  end
  local set = Util.api("setEntityCoords")
  if set and not opts.findGround then
    local ok, done = pcall(set, ped, pos, { keepVehicle = opts.keepVehicle == true })
    if ok and done then
      if heading and Util.api("setEntityHeading") then pcall(lsmp.setEntityHeading, ped, heading + 0.0) end
      return true
    end
  end
  lsmp.emitClient(id, "rlx:teleport", pos.x, pos.y, pos.z, heading, opts.findGround == true)
  return true
end

-- Freeze a player (no more movement, aiming or vehicle).
F.freezePlayer = function(_, src, frozen)
  local ped, id = pedOf(src)
  if not ped then return false end
  local control = Util.api("setPlayerControl")
  if control then
    local ok, done = pcall(control, id, frozen ~= true)
    if ok and done then return true end
  end
  lsmp.emitClient(id, "rlx:setFrozen", frozen == true)
  return true
end

F.setPlayerInvincible = function(_, src, on)
  local _, id = pedOf(src)
  local set = Util.api("setPlayerInvincible")
  if not id or not set then return false end
  local ok, done = pcall(set, id, on == true)
  return ok and done == true
end

-- An animation played on the player, decided by the server (handcuffs, frisk...).
-- opts: flag, duration (ms), blendIn, blendOut. RLX.StopPlayerAnim to stop it.
F.playPlayerAnim = function(_, src, dict, clip, opts)
  local ped, id = pedOf(src)
  if not ped or type(dict) ~= "string" or type(clip) ~= "string" then return false end
  opts = type(opts) == "table" and opts or {}
  local task = Util.api("taskPlayAnim")
  if task then
    local ok, done = pcall(task, ped, dict, clip, { flag = Util.toInt(opts.flag), duration = Util.toInt(opts.duration),
      blendIn = Util.toNumber(opts.blendIn), blendOut = Util.toNumber(opts.blendOut) })
    if ok and done then return true end
  end
  lsmp.emitClient(id, "rlx:playAnim", dict, clip, opts)
  return true
end

F.stopPlayerAnim = function(_, src)
  local ped, id = pedOf(src)
  if not ped then return false end
  local clear = Util.api("clearPedTasks")
  if clear and pcall(clear, ped) then return true end
  lsmp.emitClient(id, "rlx:stopAnim")
  return true
end

---------------------------------------------------------------------------
-- World: time and weather for everyone
---------------------------------------------------------------------------

-- { hours, minutes, seconds, paused, msPerGameMinute } (LS:MP 0.6.9+), or nil.
F.getClock = function()
  local get = Util.api("clock", "get")
  return get and get() or nil
end

-- RLX.SetClock({ hours = 22, minutes = 0, paused = true, msPerGameMinute = 60000 }) ;
-- RLX.SetClock(nil): the normal clock. Kept across restarts, like /time.
F.setClock = function(_, opts)
  if not Util.api("clock", "set") then return false, "LS:MP 0.6.9+ required" end
  if opts == nil then
    pcall(lsmp.clock.reset)
    lsmp.storage.delete("clock")
    return true
  end
  if type(opts) ~= "table" then return false, "options expected" end
  local o = {
    hours = Util.toInt(opts.hours), minutes = opts.hours ~= nil and (Util.toInt(opts.minutes) or 0) or nil,
    paused = type(opts.paused) == "boolean" and opts.paused or nil, msPerGameMinute = Util.toInt(opts.msPerGameMinute),
  }
  if o.hours and (o.hours < 0 or o.hours > 23 or o.minutes < 0 or o.minutes > 59) then return false, "invalid time" end
  if o.msPerGameMinute and (o.msPerGameMinute < 100 or o.msPerGameMinute > 3600000) then return false, "invalid speed" end
  local ok, done = pcall(lsmp.clock.set, o)
  if not ok or not done then return false, tostring(ok and lsmp.getLastError() or done) end
  local saved = lsmp.storage.get("clock")
  if type(saved) ~= "table" then saved = {} end
  for k, v in pairs(o) do saved[k] = v end
  lsmp.storage.set("clock", saved)
  return true
end

-- RLX.SetWeather("RAIN", minutes); RLX.SetWeather("auto"): the LS:MP cycle.
F.setWeather = function(_, kind, minutes)
  local w = lsmp.weather
  if not w or type(kind) ~= "string" then return false end
  if kind:lower() == "auto" then return w.resumeCycle({ transitionMs = 15000 }) == true end
  local ok, done = pcall(w.set, kind:upper(), { transitionMs = 15000, durationMs = Util.toNumber(minutes) and math.floor(minutes * 60000) or nil })
  if ok and done == true and Modules.on("seasons") then Seasons.manualWeather(minutes) end
  return ok and done == true
end

---------------------------------------------------------------------------
-- Seasons and snow (server/seasons.lua)
---------------------------------------------------------------------------

-- The season for everyone: "winter", "spring", "summer", "autumn", "none", or "auto" (the real date). seconds: time for the snow to fall or melt.
F.setSeason = function(_, name, seconds) return Seasons.set(name, seconds) end
-- The season and the mode: "winter", "manual" (or "calendar").
F.getSeason = function() return Seasons.get() end
-- The seasons of Config.Seasons.list.
F.getSeasons = function() return Seasons.names() end
-- A real layer of snow for everyone: true, false or { enabled, native, depth (m), coverage (0-1), tracks }; seconds to fall or melt.
F.setSnow = function(_, opts, seconds) return Seasons.setSnow(opts, seconds) end
-- The snow: { enabled, native, depth, coverage, tracks, seconds }.
F.getSnow = function() return Seasons.getSnow() end
-- Fresh snow: erases the tracks of feet and wheels for every player.
F.clearSnowTracks = function() return Seasons.clearTracks() end

---------------------------------------------------------------------------
-- Instances (dimensions) and protected states (server/world.lua)
---------------------------------------------------------------------------

-- local id = RLX.CreateInstance({ name = "apartment_12", population = false, temporary = true })
F.createInstance = function(from, opts) return Instances.create(opts, from) end
F.deleteInstance = function(_, id) return Instances.delete(id) end
F.getInstance = function(_, id) return Instances.get(id) end
F.getInstances = function() return Instances.all() end
-- withVehicle (default true): the vehicle they drive follows them.
F.setPlayerInstance = function(_, src, id, withVehicle) return Instances.setPlayer(src, id, withVehicle) end
F.leaveInstance = function(_, src, withVehicle) return Instances.leave(src, withVehicle) end
F.getPlayerInstance = function(_, src)
  src = Util.toInt(src)
  return src and lsmp.playerExists(src) and lsmp.getPlayerDimension(src) or nil
end
F.getInstancePlayers = function(_, id) return lsmp.getPlayersInDimension(Util.toInt(id) or 0) or {} end
-- Keys starting with prefix become server-only (players and entities): RLX.ProtectState("police:").
F.protectState = function(_, prefix) return StateGuard.protect(prefix) end
-- Can only the server write this state key?
F.isStateProtected = function(_, key) return StateGuard.isProtected(key) end

-- Ragdoll a player: RLX.RagdollPlayer(source, 4000, { direction = { x, y, z }, type = 0 }).
F.ragdollPlayer = function(_, src, ms, opts)
  local ped, id = pedOf(src)
  if not ped then return false end
  ms = Util.clamp(Util.toInt(ms) or 3000, 100, 60000)
  opts = type(opts) == "table" and opts or {}
  local dir = Util.vec(opts.direction)
  local o = { maxMs = Util.toInt(opts.maxMs) or ms, type = Util.toInt(opts.type) or 0 }
  local fn = dir and Util.api("setPedToRagdollWithFall") or Util.api("setPedToRagdoll")
  if fn then
    if dir then o.direction = dir end
    local ok, done = pcall(fn, ped, ms, o)
    if ok and done then return true end
  end
  -- Without the LS:MP setter: the client does it (and does not ask back).
  local o2 = Util.deepCopy(opts)
  o2.fromServer = true
  lsmp.emitClient(id, "rlx:ragdoll", ms, o2)
  return true
end

---------------------------------------------------------------------------
-- Decals seen by everyone (server/decals.lua, LS:MP 0.6.10+)
---------------------------------------------------------------------------

-- RLX.AddDecal({ image = "img/poster.png", position, direction, width, height, entity = netId... })
F.addDecal = function(from, def) return Decals.add(def, from) end
F.updateDecal = function(from, id, changes) return Decals.update(id, changes, from) end
-- Removes a decal.
F.removeDecal = function(from, id) return Decals.remove(id, from) end
F.getDecal = function(_, id) return Decals.get(id) end
F.getDecals = function(_, owner) return Decals.all(owner) end

---------------------------------------------------------------------------
-- Props: objects placed for every player, kept and frozen (server/props.lua)
---------------------------------------------------------------------------

-- local id, netId = RLX.AddProp({ model = "prop_barrier_work05", coords = { x, y, z }, heading = 90 })
F.addProp = function(from, def) return Props.add(def, from) end
F.getPropFromEntity = function(_, netId) return Props.fromEntity(netId) end
F.updateProp = function(from, id, changes) return Props.update(id, changes, from) end
-- Removes a prop added with RLX.AddProp.
F.removeProp = function(from, id) return Props.remove(id, from) end
F.getProp = function(_, id) return Props.get(id) end
F.getProps = function(_, owner) return Props.all(owner) end
F.getPropsInRadius = function(_, coords, radius, dimension) return Props.near(coords, radius, Util.toInt(dimension)) end

---------------------------------------------------------------------------
-- Player extension (server/extend.lua)
---------------------------------------------------------------------------

F.registerPlayerMethod = function(from, name, override) return Extend.register(name, from, override == true) end
-- The methods added or replaced on xPlayer, with their resource.
F.getPlayerMethods = function()
  local out = {}
  for name, m in pairs(Extend.methods) do out[name] = { resource = m.resource, override = m.override } end
  return out
end

---------------------------------------------------------------------------
-- Registries
---------------------------------------------------------------------------

local function reg(kind, fn)
  return function(_, name, def)
    local ok, err = fn(name, def)
    if ok then
      OpConfig.registered(kind, name)
      Registry.changed(kind, name)
    end
    return ok, err
  end
end

-- A new job: (name, { label, grades, defaultDuty, society }).
F.registerJob = reg("job", Registry.addJob)
-- A new gang: (name, { label, grades }).
F.registerGang = reg("gang", Registry.addGang)
F.registerItem = reg("item", Registry.addItem)
-- A new license: (name, label).
F.registerLicense = reg("license", Registry.addLicense)
-- A new status for every character: (name, { label, default, max, decay, inverse, color }).
F.registerStatus = function(_, name, def)
  if not Modules.on("status") then return false, "status module disabled" end
  local ok, err = Registry.addStatus(name, def)
  if ok then
    OpConfig.registered("status", name)
    Registry.changed("status", name) -- creates it for the players in game (server/player.lua)
  end
  return ok, err
end
-- A new money account for every character: { name, label, starting }.
F.registerAccount = function(_, def)
  local ok, err = Registry.addAccount(def)
  if ok then
    OpConfig.registered("account", def.name)
    Registry.changed("account", def.name) -- players in game get it at 0 (server/player.lua)
  end
  return ok, err
end

F.getJobs = function() return Registry.shared().jobs end
F.getGangs = function() return Registry.shared().gangs end
F.getItems = function() return Registry.items end
F.getAccounts = function() return Registry.shared().accounts end
F.getStatuses = function() return Registry.statuses end
F.getLicenses = function() return Registry.licenses end
F.getJob = function(_, name) return Registry.groupPublic(Registry.jobs[name]) end
F.getGang = function(_, name) return Registry.groupPublic(Registry.gangs[name]) end
F.getItem = function(_, name) return Registry.items[name] end
F.getShared = function() return Registry.shared() end

F.registerUsableItem = function(from, name) return Inventory.registerUsable(name, from) end
F.useItem = function(_, src, slot) return Inventory.use(Util.toInt(src), slot) end
F.registerHook = function(from, name) return Hooks.register(name, from) end

-- Runs a hook (yours: "garage:spawn"). Returns the (modified)
-- data, or false and the reason.
F.runHook = function(_, name, data)
  if not Hooks.valid(name) then return false, "unknown hook: " .. tostring(name) end
  if type(data) ~= "table" then data = {} end
  return Hooks.run(name, data)
end

-- A Config value (copy). getConfig(): the whole config.
F.getConfig = function(_, key)
  if key == nil then return Util.deepCopy(Config) end
  return Util.deepCopy(Config[key])
end

F.isModuleEnabled = function(_, name) return Modules.on(name) end
-- Where RLX's time goes since the start or the last reset (rlx profile): calls
-- of each resource, hooks, waits for the database, slowest queries, requests of
-- the players. resource: only this one.
F.getProfile = function(_, resource) return Profile.data(type(resource) == "string" and resource or nil) end
-- Starts the count of RLX.GetProfile again.
F.resetProfile = function() Profile.reset() return true end
-- The version of RLX.
F.getVersion = function() return { framework = Core.version, lib = Core.LIB_VERSION } end
-- The calling resource needs this RLX version or a later one ("0.32.0"). Returns
-- true when this server runs it, and the version it runs. Said in the console otherwise.
F.require = function(from, version) return Compat.declare(from, { needs = version }) end
-- Sent by lib/rlx.lua when a resource starts: the version of its library.
F.declareResource = function(from, info) return Compat.declare(from, info) end
-- Does RLX have this function? RLX.HasFunction("CreateReport"): for a feature of a newer RLX.
F.hasFunction = function(_, name) return Compat.has(F, name) end
-- The server's language (Config.Locale): "en", "fr"...
F.getLocale = function() return Config.Locale or "en" end
-- The languages the framework has texts for: { { code = "en", name = "English" }, ... }.
F.getLocales = function() return I18n.available() end
-- The texts the server owner changed for a resource (rlx/locales/custom.lua): { texts = { <lang> = { key = text } }, labels = { <lang> = { English = name } } }.
F.getCustomTexts = function(from, res)
  local c = type(CustomTexts) == "table" and CustomTexts or {}
  return { texts = Util.deepCopy(c[res or from] or {}), labels = Util.deepCopy(c.labels or {}) }
end
-- A number with the separators of the server's language: 1234.5 -> "1,234.5" (en), "1 234,5" (fr).
F.formatNumber = function(_, n, decimals) return I18n.number(n, decimals) end
-- Each resource's lib says what its translations miss (rlx locales).
F.reportLocales = function(from, report)
  if type(report) ~= "table" then return false end
  DevTools.locales[from] = report
  return true
end

-- A command of another resource, so players can type it
-- in the F8 console and the chat (see server/commands.lua).
F.registerCommand = function(from, name, info) return Commands.announce(name, info, from) end

---------------------------------------------------------------------------
-- Log
---------------------------------------------------------------------------

-- Writes in the logs (file and Discord): (category, title, message, kind, fields).
F.log = function(_, category, title, message, kind, fields) return Logs.write(category, title, message, kind, fields) end

---------------------------------------------------------------------------
-- Living objects (server/objects.lua)
---------------------------------------------------------------------------

-- A kind of object: RLX.DefineObject("plant", { model, stages, state, every, interactions, range, persist, maxPerOwner }).
-- The functions of the definition (run) stay in the calling resource (lib/rlx.lua).
F.defineObject = function(from, name, def) return Objects.define(name, def, from) end
-- Puts an object in the world: opts { id, heading, rotation, dimension, owner, state, data, persist }. Returns its id.
F.spawnObject = function(from, kind, coords, opts) return Objects.spawn(kind, coords, opts, from) end
-- One object: { id, type, coords, heading, rotation, dimension, owner, state, data, netId, created, updated }.
F.getObject = function(_, id) return Objects.get(id) end
-- Objects. filter: { type, owner, dimension, coords, radius, limit }; with coords, the closest first.
F.getObjects = function(_, filter) return Objects.find(filter) end
-- The object of a game entity (its netId), or nil.
F.getObjectFromEntity = function(_, netId) return Objects.fromEntity(netId) end
-- Changes the state: RLX.SetObjectState(id, { growth = 10 }) or RLX.SetObjectState(id, "growth", 10). Every player around sees it.
F.setObjectState = function(_, id, changes, value) return Objects.setState(id, changes, value) end
-- Moves an object (and to another dimension).
F.moveObject = function(_, id, coords, heading, dimension) return Objects.move(id, coords, heading, dimension) end
-- Removes an object for good. by: the player who removes it, for the hooks.
F.removeObject = function(_, id, by) return Objects.remove(id, by) end
-- The kinds of objects defined: { name, resource, label, count, interactions }.
F.getObjectTypes = function(_, resource) return Objects.kinds(resource) end

---------------------------------------------------------------------------
-- Reports and tickets (server/reports.lua)
---------------------------------------------------------------------------

-- Opens a ticket for the staff. source: the player who writes it, or nil (your resource).
-- opts: { message, category, target (a source or a citizenid), data, name }. Returns its id. Waits for the database.
F.createReport = function(_, src, opts) return Reports.create(src, opts) end
-- One ticket: { id, category, status ("open", "claimed", "closed"), message, author, target, coords, staff, messages, data, note, created, updated, closed }.
F.getReport = function(_, id) return Reports.get(id) end
-- Tickets. filter: { status = "active" | "open" | "claimed" | "closed", category, source (what this staff member may handle), limit }.
F.getReports = function(_, filter) return Reports.list(filter) end
-- The tickets a player wrote, newest first (open and closed). Waits for the database.
F.getPlayerReports = function(_, src, limit) return Reports.forPlayer(src, limit) end
-- A staff member takes the ticket (staff: a source, or nil for your resource).
F.claimReport = function(_, id, staff) return Reports.claim(id, staff) end
-- A message in the ticket, from its author, a staff member or your resource (source nil). The other side is told.
F.replyReport = function(_, id, src, text) return Reports.reply(id, src, text) end
-- Closes the ticket, with an optional note for its author.
F.closeReport = function(_, id, src, note) return Reports.close(id, src, note) end
-- A category of tickets: RLX.RegisterReportCategory("refund", { label = { en = "Refund" }, permission = "my.refunds" }).
F.registerReportCategory = function(_, name, def) return Reports.registerCategory(name, def) end

---------------------------------------------------------------------------
-- Interaction points and blips (server/points.lua)
---------------------------------------------------------------------------

F.addPoint = function(from, def) return Points.add(def, from) end
F.removePoint = function(_, id) return Points.remove(tostring(id)) end
F.addBlip = function(from, def) return Points.addBlip(def, from) end
F.removeBlip = function(_, id) return Points.removeBlip(tostring(id)) end
-- Changes the icon of a blip.
F.setBlipSprite = function(_, id, sprite) return Points.setBlipSprite(id, sprite) end

---------------------------------------------------------------------------
-- A player's interface, from the server (waits for their answer)
---------------------------------------------------------------------------

local function ui(kind)
  return function(_, src, opts)
    src = Util.toInt(src)
    if not src or not lsmp.playerExists(src) then return nil, "player not connected" end
    local res, err = lsmp.callClient(src, { name = "rlx:ui", timeoutMs = 300000 }, kind, opts)
    if err then return nil, err end
    if res == lsmp.null then res = nil end
    return res
  end
end
-- Opens a menu for a player: (source, { title, items }). Waits: the chosen value, or nil.
F.openMenu = ui("menu")
-- Asks a player to fill a form: (source, { title, fields }). Waits: the values, or nil.
F.input = ui("input")
-- Asks a player yes or no: (source, { title, text }). Waits for the answer: true or false.
F.confirm = ui("confirm")
-- Shows a progress bar to a player: (source, { label, duration, anim, prop }). Waits: true when done, false if cancelled.
F.progressBar = ui("progress")
-- RLX.SkillCheck(source, { difficulty = { "easy", "medium" } }) -> true | false (each entry is one round).
F.skillCheck = ui("skillcheck")
-- RLX.OpenRadial(source, { items = { { label = "Hands up", value = "handsup", icon = "hand" } } }) -> value | nil.
F.openRadial = ui("radial")
F.showTextUI = function(_, src, text) lsmp.emitClient(Util.toInt(src), "rlx:textui", text and tostring(text) or nil); return true end
-- Hides the help text of a player.
F.hideTextUI = function(_, src) lsmp.emitClient(Util.toInt(src), "rlx:textui", nil); return true end

-- Appearance editor for a player (clothing store, surgeon...).
-- opts = { categories = { "clothes", "props" } } to limit it. Returns
-- the saved appearance, or nil if the player cancelled.
F.openSkinMenu = function(_, src, opts)
  src = Util.toInt(src)
  if not src or not Players[src] then return nil, "player not loaded" end
  local res, err = lsmp.callClient(src, { name = "rlx:skin:openFor", timeoutMs = 300000 }, type(opts) == "table" and opts or {})
  if err then return nil, err end
  if res == lsmp.null then return nil end
  return res
end

F.openInventory = function(_, src) lsmp.emitClient(Util.toInt(src), "rlx:inventory:open"); return true end

-- Job menu F6 (server/jobactions.lua).
F.registerJobAction = function(from, def) return JobActions.register(def, from) end
-- Removes a job menu action.
F.unregisterJobAction = function(from, id) return JobActions.unregister(id, from) end
F.getJobActions = function(_, src) return JobActions.forPlayer(Util.toInt(src)) end

-- A player's settings (server/settings.lua): RLX.GetPlayerSetting(source, "hud.ids").
F.getPlayerSetting = function(_, src, key)
  local s = Settings.load(Util.toInt(src))
  if key == nil then return Util.deepCopy(s) end
  return Util.deepCopy(s[key])
end
F.setPlayerSetting = function(_, src, key, value)
  src = Util.toInt(src)
  local ok, err = Settings.set(src, key, value)
  if ok then lsmp.emitClient(src, "rlx:settingNet", key, value) end
  return ok, err
end

-- Targeting (server/targets.lua).
F.addTarget = function(from, def) return Targets.register(def, from) end
-- Removes a targeting option.
F.removeTarget = function(from, id) return Targets.unregister(id, from) end

-- On-screen card for a player (ID card, badge, license…), without focus:
-- { title, subtitle, photo (data:image/...), fields = { { label, value } }, duration }.
F.showCard = function(_, src, card)
  if type(card) ~= "table" then return false end
  lsmp.emitClient(Util.toInt(src), "rlx:card", card)
  return true
end

-- Dress a player again with their saved appearance (after xPlayer.setSkin).
F.applySkin = function(_, src)
  local P = player(src)
  if not P then return false end
  lsmp.emitClient(P.source, "rlx:applySkinNet", P:getSkin(), P.sex)
  return true
end

-- Clothes for a moment (uniform, prison clothes...), not saved: the saved
-- appearance comes back with RLX.ResetOutfit(source) (or RLX.ApplySkin).
--   RLX.SetOutfit(source, { components = { [11] = { 55, 0 }, [4] = { 25, 0 } }, props = { [0] = { 46, 0 } } })
-- Components 0-11 and prop anchors 0-12, as { drawable, texture } (also
-- accepted: "c11" keys, { d = , t = } values, a drawable -1 for "no prop").
-- Set by the server for everyone (LS:MP setters), or by the player's game.
-- A clothing collection: a pack name, or its hash (0: the game's own clothes).
local function collectionOf(c)
  if type(c) == "string" and #c > 0 and #c <= 64 and c:match("^[%w_%-%.]+$") then return c end
  local n = Util.toInt(c)
  if n and n >= 0 and n <= 4294967295 then return n end
  return nil
end

local function outfitList(t, max)
  local out = {}
  if type(t) ~= "table" then return out end
  for k, v in pairs(t) do
    local slot = Util.toInt(k) or Util.toInt(tostring(k):match("^[cp]?(%d+)$"))
    local d, tex, c, l
    if type(v) == "table" then
      d, tex = Util.toInt(v[1] or v.d or v.drawable), Util.toInt(v[2] or v.t or v.texture) or 0
      -- Its collection and its index inside it (RLX.StampClothes): they survive clothing packs added later.
      c, l = collectionOf(v.c or v.collection), Util.toInt(v.l or v["local"])
      if not c or not l or l < 0 or l > 254 then c, l = nil, nil end
    else
      d, tex = Util.toInt(v), 0
    end
    if slot and slot >= 0 and slot <= max and d then out[#out + 1] = { slot = slot, d = d, t = tex, c = c, l = l } end
  end
  table.sort(out, function(a, b) return a.slot < b.slot end)
  return out
end

-- Dresses a player: { components, props }.
F.setOutfit = function(_, src, outfit)
  local ped, id = pedOf(src)
  if not ped or type(outfit) ~= "table" then return false end
  -- The hook sees one form: { components = { c11 = { d, t, c, l } }, props = { p0 = { d, t, c, l } } }
  -- (c, l: the clothing collection and the index inside it, when known).
  local function keyed(list, prefix)
    local out = {}
    for _, e in ipairs(list) do out[prefix .. e.slot] = { d = e.d, t = e.t, c = e.c, l = e.l } end
    return out
  end
  outfit = { name = outfit.name, components = keyed(outfitList(outfit.components, 11), "c"), props = keyed(outfitList(outfit.props, 12), "p") }
  local hooked, why = Hooks.run("setOutfit", { source = id, outfit = outfit })
  if not hooked then return false, why or E("refused") end
  if type(hooked.outfit) == "table" then outfit = hooked.outfit end
  local comps, props = outfitList(outfit.components, 11), outfitList(outfit.props, 12)
  local setC, setP, clearP = Util.api("setPedComponentVariation"), Util.api("setPedPropIndex"), Util.api("clearPedProp")
  -- By collection when the piece has one: the player's game finds it whatever
  -- order its clothing packs loaded in.
  local setCC, setCP = Util.api("setPedCollectionComponentVariation"), Util.api("setPedCollectionPropIndex")
  local serverDone = setC ~= nil
  if setC then
    for _, c in ipairs(comps) do
      local ok, done
      if c.c ~= nil and setCC then ok, done = pcall(setCC, ped, c.slot, c.c, c.l, math.max(0, c.t)) end
      if not ok or not done then ok, done = pcall(setC, ped, c.slot, math.max(0, c.d), math.max(0, c.t)) end
      if not ok or not done then serverDone = false end
    end
    for _, p in ipairs(props) do
      local ok, done
      if p.d < 0 then
        if clearP then ok, done = pcall(clearP, ped, p.slot) end
      else
        if p.c ~= nil and setCP then ok, done = pcall(setCP, ped, p.slot, p.c, p.l, math.max(0, p.t)) end
        if (not ok or not done) and setP then ok, done = pcall(setP, ped, p.slot, p.d, math.max(0, p.t)) end
      end
      if not ok or not done then serverDone = false end
    end
  end
  -- Older server, or refused: the player's game dresses the ped (lists only:
  -- LS:MP refuses tables with holes like { [3] = ..., [11] = ... }).
  if not serverDone then lsmp.emitClient(id, "rlx:outfit", { components = comps, props = props }) end
  lsmp.emit("rlx:outfitChanged", id, outfit.name)
  return true
end
F.resetOutfit = function(from, src) return F.applySkin(from, src) end

-- Synchronized scene (LS:MP): animations played together by players and
-- entities, the same on every client (cuffing, handshake, CPR...).
--   RLX.PlaySyncScene({ coords = { x, y, z }, heading = 90.0, participants = {
--     { source = officer, dict = "mp_arrest_paired", clip = "cop_p2_back_left" },
--     { source = suspect, dict = "mp_arrest_paired", clip = "crook_p2_back_left" },
--   }, durationMs = 3500 })
-- participants: source (a player) or netId, dict, clip, blendIn, blendOut,
-- flags, offset { x, y, z, heading }. Returns the scene id, or nil and why.
F.playSyncScene = function(_, def)
  local start = Util.api("startSyncScene")
  if not start then return nil, "LS:MP synchronized scenes unavailable" end
  if type(def) ~= "table" or type(def.participants) ~= "table" then return nil, "definition expected" end
  local pos = Util.vec(def.coords or def.position)
  local parts = {}
  for _, p in ipairs(def.participants) do
    if type(p) ~= "table" or type(p.dict) ~= "string" or type(p.clip) ~= "string" then return nil, "participant: dict and clip expected" end
    local netId = Util.toInt(p.netId)
    if not netId and p.source ~= nil then netId = pedOf(p.source) end
    if not netId then return nil, "participant not found" end
    parts[#parts + 1] = { netId = netId, dict = p.dict, clip = p.clip, blendIn = Util.toNumber(p.blendIn), blendOut = Util.toNumber(p.blendOut),
      flags = Util.toInt(p.flags), ikFlags = Util.toInt(p.ikFlags), offset = type(p.offset) == "table" and p.offset or nil }
    if not pos then pos = lsmp.getEntityCoords(netId) end
  end
  if #parts == 0 or #parts > 8 or not pos then return nil, "1 to 8 participants expected" end
  local rot = type(def.rotation) == "table" and def.rotation or { x = 0.0, y = 0.0, z = Util.toNumber(def.heading) or 0.0 }
  local ok, id = pcall(start, {
    position = { x = pos.x, y = pos.y, z = pos.z }, rotation = rot, participants = parts,
    phase = Util.toNumber(def.phase), rate = Util.toNumber(def.rate), looped = def.looped == true,
    holdLastFrame = def.holdLastFrame == true, durationMs = Util.toInt(def.durationMs),
  })
  if not ok then return nil, tostring(id) end
  if not id then return nil, tostring(lsmp.getLastError() or "refused") end
  return id
end
-- Stops a synchronized scene.
F.stopSyncScene = function(_, id)
  local stop = Util.api("stopSyncScene")
  if not stop then return false end
  local ok, done = pcall(stop, Util.toInt(id))
  return ok and done == true
end

-- An image of what a player's game shows right now (LS:MP camera capture,
-- unseen by the player): data URL "data:image/jpeg;base64,...", or nil and why.
--   local img = RLX.CapturePlayerView(source, { width = 960, height = 540, quality = 70 })
-- Slow (a few frames, then the upload): call it from a thread.
F.capturePlayerView = function(_, src, opts)
  src = Util.toInt(src)
  if not src or not lsmp.playerExists(src) then return nil, "player not connected" end
  -- A capture can fail once (the game busy with another frame): tried twice.
  local lastErr
  for try = 1, 2 do
    local res, err = lsmp.callClient(src, { name = "rlx:capture", timeoutMs = 15000 }, type(opts) == "table" and opts or {})
    if not err and type(res) == "table" and type(res.image) == "string" then return res.image end
    lastErr = err and tostring(err) or (type(res) == "table" and tostring(res.err)) or "no image"
    if try == 1 then lsmp.wait(400) end
  end
  return nil, lastErr
end

-- NPCs placed by the server (server/peds.lua), with an LS:MP AI intent.
F.addPed = function(from, def) return Peds.add(def, from) end
-- Changes an NPC added with RLX.AddPed (position, animation, model...).
F.updatePed = function(from, id, changes) return Peds.update(id, changes, from) end
-- Removes an NPC added with RLX.AddPed.
F.removePed = function(from, id) return Peds.remove(id, from) end
-- An NPC added with RLX.AddPed: its definition and entity.
F.getPed = function(_, id) return Peds.get(id) end
-- Every NPC added with RLX.AddPed (by resource, or all).
F.getPeds = function(_, owner) return Peds.all(owner) end
F.getPedFromEntity = function(_, netId) return Peds.fromEntity(netId) end
-- Plays an animation on an NPC added with RLX.AddPed.
F.playPedAnim = function(_, id, dict, clip, opts) return Peds.playAnim(id, dict, clip, opts) end

-- Seen and heard (server/fx.lua).
F.attachObject = function(from, src, def) return Fx.attach(src, def, from) end
-- Takes an object attached with RLX.AttachObject out of a player's hands.
F.detachObject = function(_, id) return Fx.detach(id) end
-- The objects a player holds (RLX.AttachObject).
F.getAttachedObjects = function(_, src) return Fx.attachedTo(Util.toInt(src)) end
F.playEffect = function(_, def) return Fx.effect(def) end
-- Plays a game sound at a place for the players near it.
F.playSoundAt = function(_, def) return Fx.soundAt(def) end
F.playSoundFor = function(_, who, name, set) return Fx.soundFor(who, name, set) end
F.showBigMessage = function(_, who, def) return Fx.bigMessage(who, def) end
F.showTimer = function(_, who, def) return Fx.timer(who, def) end
-- Hides a timer shown with RLX.ShowTimer.
F.hideTimer = function(_, who, id) return Fx.hideTimer(who, id) end
-- Puts a waypoint on a player's map.
F.setWaypoint = function(_, src, coords) return Fx.waypoint(src, coords) end
F.showCountdown = function(_, who, def) return Fx.countdown(who, def) end
-- Your own sounds and music (server/fx.lua): files of rlx_ui/web/sounds or https URLs.
F.playAudio = function(from, who, def) return Fx.playAudio(who, def, from) end
-- Stops a sound played with RLX.PlayAudio.
F.stopAudio = function(_, id) return Fx.stopAudio(id) end
-- Changes the volume of a sound played with RLX.PlayAudio.
F.setAudioVolume = function(_, id, v) return Fx.setAudioVolume(id, v) end

-- Crafting (server/crafting.lua).
F.addRecipe = function(from, def) return Crafting.addRecipe(def, from) end
-- Removes a crafting recipe.
F.removeRecipe = function(_, id) return Crafting.removeRecipe(id) end
-- A workbench where recipes are made: a point (or a target only with point = false). Returns its id.
F.addCraftingBench = function(from, def) return Crafting.addBench(def, from) end
-- Removes a workbench.
F.removeCraftingBench = function(_, id) return Crafting.removeBench(id) end
F.openCrafting = function(_, src, benchId) return Crafting.open(src, benchId) end
F.craft = function(_, src, id, count) return Crafting.craft(Util.toInt(src), id, count) end
-- -> true, or false and { reason, missing = { { label, have, need } } }.
F.canCraft = function(_, src, id, count)
  local r = Crafting.recipes[tostring(id)]
  if not r then return false, { reason = E("craft_unknown"), missing = {} } end
  local ok, reason, missing = Crafting.check(src, r, count)
  if ok then return true end
  return false, { reason = reason, missing = missing or {} }
end
-- The crafting recipes, all or those of a workbench.
F.getRecipes = function(_, benchId)
  local out = {}
  for _, r in ipairs(Crafting.recipesFor(benchId and tostring(benchId) or nil)) do
    out[#out + 1] = { id = r.id, label = r.label, category = r.category, result = r.result, ingredients = r.ingredients, tools = r.tools, money = r.money }
  end
  return out
end

-- Weapons as items (server/weapons.lua, shared/weapons.lua).
F.registerWeapon = function(_, name, def) return WeaponItems.register(name, def) end
F.getWeaponRegistration = function(_, s) return WeaponItems.registration(s) end
F.registerWeaponSerial = function(_, s, cid, item) return WeaponItems.registerSerial(s, cid, item) end
F.unregisterWeaponSerial = function(_, s) return WeaponItems.unregisterSerial(s) end
F.getWeaponList = function() return { weapons = WeaponList, ammo = AmmoList, mode = Config.Weapons.mode } end

-- Characters asleep (server/sleepers.lua).
F.getSleepers = function() return Sleepers.all() end
F.getSleeper = function(_, cid) local s = Sleepers.list[tostring(cid)]; return s and { citizenid = s.citizenid, name = s.name, coords = Util.deepCopy(s.coords), heading = s.heading, dimension = s.dimension, since = s.since } or nil end
F.removeSleeper = function(_, cid) return Sleepers.remove(cid, "removed") end

-- Items on the ground (server/drops.lua).
F.dropItem = function(_, src, slot, count) return Drops.drop(Util.toInt(src), slot, count) end
F.getDrops = function() return Drops.all() end
F.getNearbyDrop = function(_, src, radius) return Drops.nearest(Util.toInt(src), radius) end

-- Asking a player (server/requests.lua): true, false, or nil (no answer). Waits.
F.requestPlayer = function(_, target, def) return Requests.ask(target, def) end
-- Takes every object a player holds out of their hands.
F.detachAllObjects = function(_, src) return Fx.detachAll(Util.toInt(src)) end

-- Routes of checkpoints, passed as the SERVER sees them (server/routes.lua).
-- RLX.StartRoute(source, def, fn) in lib/rlx.lua.
F.startRoute = function(from, src, def) return Routes.start(src, def, from) end
-- Ends a player's route of checkpoints.
F.stopRoute = function(_, src) return Routes.stop(src) end
F.getRoute = function(_, src) return Routes.get(src) end

-- A scripted camera path for a player: waits until it ends.
--   RLX.PlayCamera(source, { points = { { coords, lookAt | rotation, fov, duration } }, blend, ease, skip, hideHud })
--   -> true | "skipped" | false
F.playCamera = ui("camera")

-- A dialog with a character: the camera on its face, its name, what it says,
-- the answers. -> the value of the answer, or nil (closed).
--   RLX.OpenDialog(source, { ped = "mechanic" (an RLX.AddPed id) | netId = n,
--     title = "Mechanic", text = "...", options = { { label, value, icon } } })
local openDialog = ui("dialog")
F.openDialog = function(from, src, opts)
  if type(opts) ~= "table" then return nil, "options expected" end
  local o = {}
  for k, v in pairs(opts) do o[k] = v end
  if o.ped ~= nil then
    local p = Peds.list[tostring(o.ped)]
    o.netId = p and p.netId or nil
    if not o.title and p and p.data and p.data.name then o.title = p.data.name end
    o.ped = nil
  end
  if type(o.options) == "table" then
    local list = {}
    for i, op in ipairs(o.options) do
      if i > 9 then break end
      if type(op) == "table" then list[#list + 1] = { label = tostring(op.label or op.value or i):sub(1, 80), value = op.value == nil and i or op.value, icon = op.icon } end
    end
    o.options = list
  end
  return openDialog(from, src, o)
end

-- Zones watched by the server (server/zonewatch.lua): RLX.AddZoneTrigger in lib/rlx.lua.
F.addZoneTrigger = function(from, def) return ZoneWatch.add(def, from) end
-- Stops watching a zone.
F.removeZoneTrigger = function(from, id) return ZoneWatch.remove(id, from) end
-- The players inside a zone watched by the server (RLX.AddZoneTrigger).
F.getPlayersInZone = function(from, id, owner) return ZoneWatch.players(id, owner or from) end
-- Is this player inside a zone watched by the server?
F.isPlayerInZone = function(from, src, id, owner)
  local inside = ZoneWatch.inside[tostring(owner or from) .. ":" .. tostring(id)]
  return inside ~= nil and inside[Util.toInt(src) or -1] == true
end

-- Time played and AFK (server/activity.lua).
F.getPlayerPlaytime = function(_, src) return Activity.playtime(src) end
F.isPlayerAfk = function(_, src) return Activity.isAfk(src) end
-- Screens in the world (server/screens.lua): a page of your resource, live, on
-- a wall or a vehicle, for every player. RLX.EmitScreen(id, name, ...) to the page.
F.addScreen = function(from, def) return Screens.add(def, from) end
-- Removes a screen.
F.removeScreen = function(from, id) return Screens.remove(id, from) end
F.emitScreen = function(from, id, name, ...) return Screens.emit(id, from, name, ...) end
-- The screens placed in the world (RLX.AddScreen).
F.getScreens = function(_, owner) return Screens.all(owner) end

-- Scheduled tasks (server/cron.lua): RLX.AddCron(def, fn) in lib/rlx.lua.
F.addCron = function(from, def) return Cron.add(def, from) end
-- Stops a scheduled task.
F.removeCron = function(from, id) return Cron.remove(id, from) end

-- Spectating (server/spectate.lua): the watcher's camera follows the target,
-- live; their own character waits frozen out of sight. Backspace stops it.
F.spectatePlayer = function(_, watcher, target) return Spectate.start(watcher, target) end
F.stopSpectating = function(_, watcher) return Spectate.stop(watcher) end
F.getSpectating = function(_, watcher) return Spectate.get(watcher) end

-- Points moved in game by the staff (/movepoint): where a point really is.
F.getPointCoords = function(_, id) return Points.coordsOf(id) end
F.movePoint = function(_, id, coords) return Points.move(id, coords) end
F.getPointsInRadius = function(_, coords, radius) return Points.near(coords, Util.toNumber(radius)) end

-- A character's portrait (data:image/webp;base64,...), or nil.
F.getCharacterPhoto = function(_, charOrCitizen) return Characters.getPhoto(charOrCitizen) end

-- Stashes (server/stashes.lua).
F.registerStash = function(from, id, def) return Stashes.register(id, def, from) end
-- A stash: { id, label, items, weight, maxWeight }.
F.getStash = function(_, id) return Stashes.get(id) end
F.openStash = function(_, src, id) return Stashes.open(Util.toInt(src), id) end
F.closeStash = function(_, src) return Stashes.close(Util.toInt(src)) end
-- Can this player open this stash (job, grade, owner, keys)?
F.canAccessStash = function(_, src, id) return Stashes.canAccess(Util.toInt(src), id) end
-- Puts items in a stash: (id, item, count, metadata).
F.addStashItem = function(_, id, name, count, metadata) return Stashes.add(id, name, count, metadata) end
-- Takes items out of a stash: (id, item, count, slot or metadata).
F.removeStashItem = function(_, id, name, count, which) return Stashes.remove(id, name, count, which) end
-- Empties a stash.
F.clearStash = function(_, id) return Stashes.clear(id) end
-- How many of an item a stash holds.
F.getStashItemCount = function(_, id, name)
  local s = Stashes.get(id)
  local n = 0
  for _, it in ipairs(s and s.items or {}) do if it.name == name then n = n + it.count end end
  return n
end

-- Properties of the vehicle the player is in (read by their client).
F.getVehicleProperties = function(_, src, netId)
  local res, err = lsmp.callClient(Util.toInt(src), "rlx:getVehicleProps", Util.toInt(netId))
  if err then return nil, err end
  return res
end

---------------------------------------------------------------------------
-- Vehicles (server/vehicles.lua)
---------------------------------------------------------------------------

-- Gives a vehicle to a character (citizenid, model, { plate, props, garage }). Returns the plate.
F.addVehicle = function(_, citizenid, model, opts) return Vehicles.add(citizenid, model, opts) end
F.getVehicle = function(_, plate) return Vehicles.get(plate) end
-- The vehicles of a character (citizenid). Waits for the database.
F.getVehiclesByOwner = function(_, citizenid) return Vehicles.getByOwner(citizenid) end
-- Saves the looks of an owned vehicle (plate, props).
F.setVehicleProperties = function(_, plate, props) return Vehicles.setProps(plate, props) end
-- Puts an owned vehicle in a garage, stored or not.
F.setVehicleGarage = function(_, plate, garage, stored) return Vehicles.setGarage(plate, garage, stored) end
-- Gives an owned vehicle to another character (plate, citizenid).
F.setVehicleOwner = function(_, plate, citizenid) return Vehicles.setOwner(plate, citizenid) end
-- Deletes an owned vehicle for good (by plate).
F.removeVehicle = function(_, plate) return Vehicles.remove(plate) end
-- Takes an owned vehicle out at a place: (plate, coords, { heading, owner, warp }). Returns its netId.
F.spawnOwnedVehicle = function(_, plate, coords, opts) return Vehicles.spawn(plate, coords, opts) end
F.storeVehicle = function(_, plate, props, garage)
  local clean = Vehicles.cleanPlate(plate)
  if not clean then return false, "invalid plate" end
  local hooked, why = Hooks.run("storeVehicle", { plate = clean, garage = garage }, { "plate" })
  if not hooked then return false, why or E("refused") end
  return Vehicles.despawn(clean, props, hooked.garage)
end
F.spawnVehicle = function(_, model, coords, opts) return Vehicles.create(model, coords, opts) end
-- The plate of a vehicle spawned by RLX (by netId).
F.getVehiclePlate = function(_, netId) return Vehicles.plateOf(netId) end
-- The netId of an owned vehicle out in the world (by plate), or nil.
F.getSpawnedVehicle = function(_, plate) return Vehicles.spawned[Vehicles.cleanPlate(plate) or ""] end
-- A free plate for a new vehicle.
F.generatePlate = function() return Vehicles.generatePlate() end

---------------------------------------------------------------------------
-- Companies (server/societies.lua)
---------------------------------------------------------------------------

-- A company account: (name, label, money).
F.registerSociety = function(_, name, label, money) return Societies.register(name, label, money) end
-- A company: { name, label, money }.
F.getSociety = function(_, name) return Societies.get(name) end
-- Every company with its balance.
F.getSocieties = function() return Societies.all() end
-- The balance of a company account.
F.getSocietyMoney = function(_, name) return Societies.getMoney(name) end
-- Adds money to a company account. Returns true, or false and the reason.
F.addSocietyMoney = function(_, name, amount, reason) return Societies.addMoney(name, amount, reason) end
F.removeSocietyMoney = function(_, name, amount, reason) return Societies.removeMoney(name, amount, reason) end
-- Sets the balance of a company account.
F.setSocietyMoney = function(_, name, amount, reason) return Societies.setMoney(name, amount, reason) end

---------------------------------------------------------------------------
-- Vehicle keys and locks (server/carkeys.lua)
---------------------------------------------------------------------------

F.giveVehicleKeys = function(_, src, plate, opts) return CarKeys.give(src, plate, opts) end
F.removeVehicleKeys = function(_, src, plate) return CarKeys.remove(src, plate) end
F.hasVehicleKeys = function(_, src, plate) return CarKeys.has(src, plate) end
F.getVehicleKeys = function(_, src) return CarKeys.list(src) end
F.setVehicleLocked = function(_, netId, locked, src) return CarKeys.setLocked(netId, locked, src) end
-- Is this vehicle locked (by netId)?
F.isVehicleLocked = function(_, netId) return CarKeys.isLocked(netId) end

---------------------------------------------------------------------------
-- Statements and transfers (server/transactions.lua)
---------------------------------------------------------------------------

-- RLX.GetTransactions(source | citizenid, { account = "bank", limit = 20, before = id })
F.getTransactions = function(_, who, opts) return Transactions.forCharacter(who, opts) end
-- The statement of a company: its last movements, newest first.
F.getSocietyTransactions = function(_, name, opts) return Transactions.forSociety(name, opts) end
F.registerMoneyReason = function(_, prefix, label) return Transactions.registerReason(prefix, label) end
-- The readable label of a money reason ("salary" -> "Paycheck").
F.describeMoneyReason = function(_, reason) return Transactions.describe(reason) end
F.transferMoney = function(_, from, to, amount, opts) return Transactions.transfer(from, to, amount, opts) end

-- Account numbers and bank cards (server/banking.lua).
F.getIban = function(_, who) return Banking.ibanOf(who) end
F.getIbanOwner = function(_, iban) return Banking.ownerInfo(iban) end
F.formatIban = function(_, iban) local n = Banking.normalize(iban); return n and Banking.format(n) or nil end
F.issueBankCard = function(_, src) return Banking.issueCard(src) end
F.getBankCard = function(_, src) return Banking.cardOf(src) end

---------------------------------------------------------------------------
-- Shops (server/shops.lua)
---------------------------------------------------------------------------

-- A shop that sells or buys: (id, { label, items, mode, accounts, society, job, license, coords }).
F.registerShop = function(from, id, def) return Shops.register(id, def, from) end
-- Removes a shop.
F.removeShop = function(_, id) return Shops.remove(id) end
-- A shop registered with RLX.RegisterShop.
F.getShop = function(_, id) return Shops.get(id) end
-- Every shop registered with RLX.RegisterShop.
F.getShops = function(_, owner) return Shops.all(owner) end
F.openShop = function(_, src, id) return Shops.open(src, id) end
F.buyFromShop = function(_, src, id, item, count, account) return Shops.buy(src, id, item, count, account) end
-- Sells items to a shop in buy mode (pawn shop): (source, shop, item, count).
F.sellToShop = function(_, src, id, item, count) return Shops.sell(src, id, item, count) end

---------------------------------------------------------------------------
-- Homes (server/properties.lua)
---------------------------------------------------------------------------

-- Creates or updates a home: { id, label, interior, price, entrance, garage... }.
F.addProperty = function(_, def) return Properties.add(def) end
-- Deletes a home.
F.removeProperty = function(_, id) return Properties.remove(id) end
F.getProperty = function(_, id) return Properties.get(id) end
-- Every home.
F.getProperties = function(_, filter) return Properties.all(filter) end
-- The homes of a character (citizenid).
F.getPropertiesByOwner = function(_, cid) return Properties.ofCharacter(tostring(cid)) end
F.setPropertyOwner = function(_, id, cid) return Properties.setOwner(id, cid) end
F.givePropertyKey = function(_, id, cid) return Properties.giveKey(id, cid) end
-- Takes the keys of a home back from a player or a character.
F.removePropertyKey = function(_, id, cid) return Properties.removeKey(id, cid) end
-- Can this player (source) or character (citizenid) open this home: owner, or a valid key.
F.hasPropertyAccess = function(_, who, id) return Properties.hasAccess(who, id) end
F.setPropertyLocked = function(_, id, locked) return Properties.setLocked(id, locked) end
F.setPropertyData = function(_, id, key, value) return Properties.setData(id, key, value) end
F.enterProperty = function(_, src, id, opts) return Properties.enter(src, id, opts) end
F.exitProperty = function(_, src) return Properties.exit(src) end
F.getPlayerProperty = function(_, src) return Properties.playerProperty(src) end
F.getPropertyInteriors = function() return Properties.interiorList() end
F.addPropertyInterior = function(_, key, def) return Properties.addInterior(key, def) end
F.buyProperty = function(_, src, id, account) return Properties.buy(src, id, account) end
F.sellProperty = function(_, src, id) return Properties.sell(src, id) end
F.changePropertyLocks = function(_, id) return Properties.changeLocks(id) end

-- Several changes, all or nothing (server/transact.lua). RLX.Transaction(fn) in lib/rlx.lua.
F.transaction = function(from, steps) return Transact.request(from, steps) end

-- What a resource needs: RLX.DeclareRights({ money = "why", items = "why" }) (server/rights.lua).
F.declareRights = function(from, list) return Rights.declare(from, list) end
-- What each resource may do, declared and used, for an admin panel.
F.getRights = function(_, resource) return Rights.view(resource) end
-- May this resource (the caller when nil) change this? true, or false and why.
F.hasRight = function(from, right, resource) return Rights.allowed(resource or from, right, resource ~= nil or Rights.isSure()) end

-- The life of an item: where it is now, and its history (server/identity.lua).
F.findItem = function(_, uid) return Identity.find(uid) end
-- The life of an item, latest first: { { action, item, from, to, resource, time } }.
F.getItemHistory = function(_, uid, limit) return Identity.history(uid, limit) end

-- Papers as items (server/documents.lua).
F.issueIdCard = function(_, src) return Documents.idCard(src) end
-- Gives the player the card of a license they have, as an item.
F.issueLicenseCard = function(_, src, license) return Documents.licenseCard(src, license) end
-- Gives the player the registration papers of a vehicle, as an item.
F.issueVehiclePapers = function(_, src, plate) return Documents.vehiclePapers(src, plate) end
F.getDocumentCard = function(_, metadata) return Documents.card(metadata) end
-- Gives the player the badge of their job, as an item.
F.issueBadge = function(_, src) return Documents.badge(src) end

---------------------------------------------------------------------------
-- Offline characters (server/offline.lua)
---------------------------------------------------------------------------

F.getCharacter = function(_, citizenid) return Offline.getCharacter(citizenid) end
F.getEmployees = function(_, job) return Offline.getEmployees(job) end
F.getGangMembers = function(_, gang) return Offline.getGangMembers(gang) end
-- Changes the job of a character who is not in game.
F.setJobOffline = function(_, citizenid, job, grade) return Offline.setJob(citizenid, job, grade) end
-- Changes the gang of a character who is not in game.
F.setGangOffline = function(_, citizenid, gang, grade) return Offline.setGang(citizenid, gang, grade) end
F.addAccountMoneyOffline = function(_, citizenid, account, amount, reason) return Offline.addAccountMoney(citizenid, account, amount, reason) end
-- The inventory of a character, in game or not: the same list as xPlayer.getInventory.
F.getInventoryOffline = function(_, citizenid) return Offline.getInventory(citizenid) end
-- Gives an item to a character who is not in game. Refused if it is too heavy or there is no room.
F.addItemOffline = function(_, citizenid, item, count, metadata) return Offline.addItem(citizenid, item, count, metadata) end
-- Takes an item from a character who is not in game. which: a stack number, metadata, or an item number (uid).
F.removeItemOffline = function(_, citizenid, item, count, which) return Offline.removeItem(citizenid, item, count, which) end

---------------------------------------------------------------------------
-- Lua bridge (local event) and call (JavaScript, others)
---------------------------------------------------------------------------

-- Old names of functions: still answered, and reported (server/compat.lua).
local function call(from, fn, args)
  if Compat.RENAMED[fn] then fn = Compat.usedOld(from, fn) end
  local f = F[fn]
  if not f then
    DevTools.unknown(from, fn)
    return { ok = false, err = "unknown RLX function: " .. tostring(fn), code = "unknown_function" }
  end
  -- Its module is off (Config.Modules): nothing done, nil and the reason.
  local off = Modules.refuse(fn)
  if off then return { ok = true, r2 = off, code = "module_disabled" } end
  -- Someone speaks under the name of another resource, or without the right.
  if Rights.known[from] and not Rights.isSure() then
    Rights.refuse(from, "money", fn)
    return { ok = true, r2 = "right_missing:identity", code = "right_missing" }
  end
  local right, what = Rights.needed(fn, args)
  local refused = right and Rights.refuse(from, right, what)
  if refused then return { ok = true, r2 = refused, code = "right_missing" } end
  Errors.reset()
  local co = coroutine.running()
  local before = co and API.callers[co]
  if co then API.callers[co] = from end
  local ok, a, b = pcall(f, from, Util.unpack(args))
  if co then API.callers[co] = before end
  if not ok then
    lsmp.warn("[RLX] " .. tostring(from) .. " -> " .. fn .. ": " .. tostring(a))
    return { ok = false, err = tostring(a), code = "exception" }
  end
  -- A failure: nil (or false) and the reason, with its stable code.
  local code = nil
  if (a == nil or a == false) and b ~= nil then code = Errors.codeOf(b) end
  return { ok = true, r1 = a, r2 = b, code = code }
end

-- Every call, counted and traced on demand (`rlx trace <resource>`).
local function invoke(from, fn, args)
  -- Answers to a hook or a player method: not a call of its own.
  if fn == "hookResult" then Hooks.answer(from, Util.unpack(args)); return { ok = true } end
  if fn == "methodResult" then Extend.answer(from, Util.unpack(args)); return { ok = true } end
  local t0 = lsmp.nowMs()
  local reply = call(from, fn, args)
  DevTools.called(from, fn, args, reply, lsmp.nowMs() - t0)
  return reply
end

-- The channels themselves (who is calling): server/rights.lua.
Rights.invoke = invoke

Rights.query = function(from, sql, params)
  if type(sql) ~= "string" then return { ok = false, err = "query expected" } end
  local refused = Rights.refuse(from, "database", "RLX.DB")
  if refused then return { ok = false, err = refused, code = "right_missing" } end
  if not DB.waitReady(15000) then return { ok = false, err = "database unavailable" } end
  local res, err = DB.query(sql, type(params) == "table" and params or {}, from)
  if res == nil then return { ok = false, err = err } end
  return { ok = true, result = res }
end

---------------------------------------------------------------------------
-- Client calls (the player `source` cannot be faked; everything
-- else comes from them and is checked).
---------------------------------------------------------------------------

-- Uniform answer: { ok, data, err }.
local function clientCall(name, fn)
  lsmp.onCall(name, function(source, ...)
    local t0 = lsmp.nowMs()
    local ok, data, err = pcall(fn, source, ...)
    Profile.request(name, lsmp.nowMs() - t0)
    if not ok then
      lsmp.warn("[RLX] " .. name .. " (#" .. tostring(source) .. "): " .. tostring(data))
      return { ok = false, err = "error" }
    end
    if data == nil or data == false then return { ok = false, err = err and tostring(err) or nil } end
    return { ok = true, data = data }
  end)
end

-- One call at a time per player for what touches the database.
local busy = {}
local function once(fn)
  return function(source, ...)
    if busy[source] then return nil, E("char_busy") end
    busy[source] = true
    local ok, a, b = pcall(fn, source, ...)
    busy[source] = nil
    if not ok then error(a, 0) end
    return a, b
  end
end

clientCall("rlx:session", once(function(source) return Characters.session(source) end))
-- rlx client part reloaded: the character in game, if there is one
-- (waits for the resume if the server restarts too).
clientCall("rlx:resume", function(source)
  local waited = 0
  while Characters.resuming and waited < 15000 do lsmp.wait(100); waited = waited + 100 end
  local P = Players[source]
  if not P then return false end
  return { player = P:toClient(), shared = Registry.shared() }
end)
clientCall("rlx:createCharacter", once(function(source, input) return Characters.create(source, input) end))
clientCall("rlx:selectCharacter", once(function(source, id) return Characters.select(source, id) end))
clientCall("rlx:deleteCharacter", once(function(source, id) return Characters.delete(source, id) end))

clientCall("rlx:getPlayerData", function(source)
  local P = Players[source]
  return P and P:toClient() or nil
end)

clientCall("rlx:useItem", function(source, slot)
  if not Modules.on("inventory") then return nil end
  local ok, res = Inventory.use(source, slot)
  if not ok then
    if res then Players[source]:showNotification(res, "error") end
    return nil, res
  end
  return { close = res == true }
end)

-- The inventory window: move, split, drop; the hotbar uses a box of the grid.
clientCall("rlx:moveItem", function(source, slot, toPos)
  local P = Players[source]
  if not P or not Modules.on("inventory") then return nil end
  return P:moveItem(slot, toPos)
end)
clientCall("rlx:splitItem", function(source, slot, count, toPos)
  local P = Players[source]
  if not P or not Modules.on("inventory") then return nil end
  local ok, err = P:splitItem(slot, count, toPos)
  if not ok and err then P:showNotification(err, "error") end
  return ok, err
end)
clientCall("rlx:dropItem", function(source, slot, count)
  if not Modules.on("inventory") then return nil end
  local ok, err = Drops.drop(source, slot, count)
  if not ok and err and Players[source] then Players[source]:showNotification(err, "error") end
  return ok, err
end)
-- The bag on the ground closest to the player (the window shows it on the right).
clientCall("rlx:nearDrop", function(source)
  if not Modules.on("inventory") then return nil end
  return Drops.nearest(source, 2.0)
end)
clientCall("rlx:useHotbar", function(source, pos)
  local P = Players[source]
  if not P or not Modules.on("inventory") then return nil end
  local slot = P:slotAtPos(pos)
  if not slot then return nil end
  local ok, res = Inventory.use(source, slot)
  if not ok and res then P:showNotification(res, "error") end
  return ok
end)

clientCall("rlx:giveItem", function(source, target, slot, count)
  if not Modules.on("inventory") then return nil end
  local ok, err = Inventory.give(source, Util.toInt(target), slot, count)
  if not ok and Players[source] then Players[source]:showNotification(err or "?", "error") end
  return ok, err
end)

clientCall("rlx:giveMoney", function(source, target, amount)
  local ok, err = Inventory.giveMoney(source, Util.toInt(target), amount)
  if not ok and Players[source] then Players[source]:showNotification(err or "?", "error") end
  return ok, err
end)

clientCall("rlx:respawn", function(source) return Core.respawn(source) end)

-- Stashes: the player's inventory window.
local function stashReply(source, ok, err)
  if not ok and err and Players[source] then Players[source]:showNotification(err, "error") end
  return ok, err
end
clientCall("rlx:openStash", function(source, id)
  if type(id) ~= "string" then return nil, "invalid stash" end
  return stashReply(source, Stashes.open(source, id))
end)
clientCall("rlx:stashMove", function(source, dir, slot, count, toPos)
  if dir == "deposit" then return stashReply(source, Stashes.deposit(source, slot, count)) end
  if dir == "take" then return stashReply(source, Stashes.take(source, slot, count, toPos)) end
  return nil, "unknown direction"
end)
clientCall("rlx:closeStash", function(source) return Stashes.close(source) end)

-- Player settings (keys, preferences), kept with their account.
clientCall("rlx:settings", function(source) return { settings = Settings.load(source) } end)
clientCall("rlx:setSetting", function(source, key, value) return Settings.set(source, key, value) end)

-- Targeting.
clientCall("rlx:targets", function() return Targets.forClient() end)
clientCall("rlx:target", function(source, key, info)
  if type(key) ~= "string" then return nil, "invalid option" end
  local ok, err = Targets.run(source, key, info)
  if not ok and err and Players[source] then Players[source]:showNotification(err, "error") end
  return ok, err
end)

-- Character portrait, taken by their client (render scene).
clientCall("rlx:savePhoto", function(source, dataUrl) return Characters.savePhoto(source, dataUrl) end)

-- Job menu (F6).
-- The client's own ragdoll did not take (RLX.Ragdoll): the server applies it.
local lastRagdoll = {}
clientCall("rlx:ragdollSelf", function(source, ms, opts)
  local now = lsmp.nowMs and lsmp.nowMs() or os.time() * 1000
  if lastRagdoll[source] and now - lastRagdoll[source] < 500 then return false end
  lastRagdoll[source] = now
  return F.ragdollPlayer(nil, source, ms, opts)
end)
lsmp.on("playerLeave", function(id) lastRagdoll[id] = nil end)

-- Decals (server/decals.lua): the list, then each image once.
clientCall("rlx:decals", function() return { list = Decals.all() } end)
-- The props' entities with their flags (a client that (re)starts protects them).
clientCall("rlx:propEntities", function()
  local out = {}
  for _, p in pairs(Props.list) do
    if p.netId then
      local f = Props.flags(p)
      f.netId = p.netId
      out[#out + 1] = f
    end
  end
  return { list = out }
end)
local imageAsks = {}
clientCall("rlx:decalImage", function(source, key)
  local now = lsmp.nowMs()
  local a = imageAsks[source]
  if not a or now - a.t > 10000 then a = { t = now, n = 0 }; imageAsks[source] = a end
  a.n = a.n + 1
  if a.n > 40 then return false, "too many image requests" end
  local data = type(key) == "string" and Decals.images[key]
  if not data then return false, "unknown image" end
  local mark = Util.api("bytes")
  return { data = mark and mark(data) or data }
end)
lsmp.on("playerLeave", function(id) imageAsks[id] = nil end)

clientCall("rlx:jobActions", function(source) return { list = JobActions.forPlayer(source) } end)
clientCall("rlx:jobAction", function(source, key, target)
  if type(key) ~= "string" then return nil, "invalid action" end
  local ok, err = JobActions.run(source, key, target)
  if not ok and err and Players[source] then Players[source]:showNotification(err, "error") end
  return ok, err
end)

-- The appearance editor (rlx_skin or another) saves the player's appearance.
clientCall("rlx:saveSkin", function(source, skin)
  local P = Players[source]
  if not P or type(skin) ~= "table" then return nil, "invalid appearance" end
  local ok, text = pcall(lsmp.json.encode, skin)
  if not ok or #text > 32768 then return nil, "appearance too large" end
  return P:setSkin(skin)
end)

-- Position and heading, sent regularly by the client (for saving).
lsmp.onClient("rlx:position", function(source, x, y, z, heading)
  local P = Players[source]
  x, y, z, heading = Util.toNumber(x), Util.toNumber(y), Util.toNumber(z), Util.toNumber(heading)
  if not P or not x or not y or not z then return end
  if math.abs(x) > 20000 or math.abs(y) > 20000 or z < -500 or z > 3000 then return end
  P.position = { x = x, y = y, z = z, heading = heading or 0.0 }
end)

lsmp.onClient("rlx:spawned", function(source)
  local P = Players[source]
  if P then lsmp.emit("rlx:playerSpawned", source, P.charId) end
end)
