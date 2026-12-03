-- RLX (client): game tools (vehicles, nearby players, animations) and
-- small actions asked by the server (freeze, repair, state damage).
-- The other client resources reach them through the lib:
--   RLX.GetClosestPlayer(3.0), RLX.GetVehicleProperties(netId), RLX.PlayAnim(...)...

if lsmp.gameType() ~= "MP" then return end

Game = {}

---------------------------------------------------------------------------
-- Vehicle properties
---------------------------------------------------------------------------

local MODS = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 48 }
local TOGGLES = { 18, 20, 22 } -- turbo, tyre smoke, xenon

local function round(v, n) local m = 10 ^ (n or 1); return math.floor((v or 0) * m + 0.5) / m end

-- The names of some natives change between LS:MP versions
-- (isVehicleNeonLightEnabled missing in 0.6.8...): each native is looked up
-- under several names, and a native that cannot be found is simply skipped.
local nativeCache = {}
local function nat(...)
  local key = table.concat({ ... }, "|")
  local hit = nativeCache[key]
  if hit ~= nil then return hit or nil end
  for _, name in ipairs({ ... }) do
    local ok, f = pcall(function() return _ENV[name] end)
    if ok and type(f) == "function" then nativeCache[key] = f; return f end
  end
  nativeCache[key] = false
  return nil
end
-- Calls the first native found; nothing (nil) if it does not exist or fails.
local function call(names, ...)
  local f = nat(table.unpack(names))
  if not f then return nil end
  local res = table.pack(pcall(f, ...))
  if not res[1] then return nil end
  return table.unpack(res, 2, res.n)
end
Game.native, Game.callNative = nat, call

local N = {
  colours = { "getVehicleColours", "getVehicleColors" },
  setColours = { "setVehicleColours", "setVehicleColors" },
  extraColours = { "getVehicleExtraColours", "getVehicleExtraColors" },
  setExtraColours = { "setVehicleExtraColours", "setVehicleExtraColors" },
  mod = { "getVehicleMod" }, setMod = { "setVehicleMod" }, modKit = { "setVehicleModKit" },
  toggleOn = { "isToggleModOn" }, toggle = { "toggleVehicleMod" },
  extraExists = { "doesExtraExist" }, extraOn = { "isVehicleExtraTurnedOn" }, setExtra = { "setVehicleExtra" },
  neonOn = { "isVehicleNeonLightEnabled", "getVehicleNeonLightEnabled", "isVehicleNeonEnabled", "getVehicleNeonEnabled", "_isVehicleNeonLightEnabled" },
  setNeonOn = { "setVehicleNeonLightEnabled", "setVehicleNeonEnabled", "_setVehicleNeonLightEnabled" },
  neonColour = { "getVehicleNeonLightsColour", "getVehicleNeonLightsColor", "getVehicleNeonColour", "getVehicleNeonColor", "_getVehicleNeonLightsColour" },
  setNeonColour = { "setVehicleNeonLightsColour", "setVehicleNeonLightsColor", "setVehicleNeonColour", "setVehicleNeonColor", "_setVehicleNeonLightsColour" },
  smoke = { "getVehicleTyreSmokeColor", "getVehicleTyreSmokeColour" },
  setSmoke = { "setVehicleTyreSmokeColor", "setVehicleTyreSmokeColour" },
  plate = { "getVehicleNumberPlateText" }, setPlate = { "setVehicleNumberPlateText" },
  plateIndex = { "getVehicleNumberPlateTextIndex" }, setPlateIndex = { "setVehicleNumberPlateTextIndex" },
  wheels = { "getVehicleWheelType" }, setWheels = { "setVehicleWheelType" },
  tint = { "getVehicleWindowTint" }, setTint = { "setVehicleWindowTint" },
  livery = { "getVehicleLivery" }, setLivery = { "setVehicleLivery" },
  engine = { "getVehicleEngineHealth" }, setEngine = { "setVehicleEngineHealth" },
  body = { "getVehicleBodyHealth" }, setBody = { "setVehicleBodyHealth" },
  fuel = { "getVehicleFuelLevel" }, setFuel = { "setVehicleFuelLevel" },
  dirt = { "getVehicleDirtLevel" }, setDirt = { "setVehicleDirtLevel" },
}

function Game.getVehicleProperties(veh)
  if not veh or veh == 0 or not doesEntityExist(veh) then return nil end
  local primary, secondary = call(N.colours, veh)
  local pearl, wheel = call(N.extraColours, veh)
  local mods = {}
  for _, i in ipairs(MODS) do mods["m" .. i] = call(N.mod, veh, i) end
  local toggles = {}
  for _, i in ipairs(TOGGLES) do toggles["t" .. i] = call(N.toggleOn, veh, i) end
  local extras = {}
  for i = 0, 14 do
    if call(N.extraExists, veh, i) then extras["e" .. i] = call(N.extraOn, veh, i) end
  end
  local neon = {}
  for i = 0, 3 do
    local on = call(N.neonOn, veh, i)
    if on ~= nil then neon["n" .. i] = on == true or on == 1 end
  end
  local nr, ng, nb = call(N.neonColour, veh)
  local sr, sg, sb = call(N.smoke, veh)
  local engine, body = call(N.engine, veh), call(N.body, veh)
  local fuel, dirt = call(N.fuel, veh), call(N.dirt, veh)
  return {
    model = getEntityModel(veh),
    plate = Util.trim(call(N.plate, veh) or ""),
    plateIndex = call(N.plateIndex, veh),
    color1 = primary, color2 = secondary, pearlescent = pearl, wheelColor = wheel,
    wheels = call(N.wheels, veh),
    windowTint = call(N.tint, veh),
    livery = call(N.livery, veh),
    mods = mods, toggles = toggles, extras = extras, neon = neon,
    neonColor = { r = nr or 255, g = ng or 255, b = nb or 255 },
    smokeColor = { r = sr or 255, g = sg or 255, b = sb or 255 },
    engineHealth = engine and round(engine, 1) or nil,
    bodyHealth = body and round(body, 1) or nil,
    fuel = fuel and round(fuel, 1) or nil,
    dirt = dirt and round(dirt, 1) or nil,
  }
end

function Game.setVehicleProperties(veh, p)
  if not veh or veh == 0 or type(p) ~= "table" then return false end
  call(N.modKit, veh, 0)
  if p.plate then call(N.setPlate, veh, tostring(p.plate)) end
  if p.plateIndex then call(N.setPlateIndex, veh, p.plateIndex) end
  if p.color1 or p.color2 then
    local c1, c2 = call(N.colours, veh)
    call(N.setColours, veh, p.color1 or c1 or 0, p.color2 or c2 or 0)
  end
  if p.pearlescent or p.wheelColor then
    local pe, wh = call(N.extraColours, veh)
    call(N.setExtraColours, veh, p.pearlescent or pe or 0, p.wheelColor or wh or 0)
  end
  if p.wheels then call(N.setWheels, veh, p.wheels) end
  if p.windowTint then call(N.setTint, veh, p.windowTint) end
  if type(p.mods) == "table" then
    for key, v in pairs(p.mods) do
      local i = tonumber(tostring(key):match("^m(%d+)$"))
      if i and math.type(v) == "integer" then call(N.setMod, veh, i, v, false) end
    end
  end
  if type(p.toggles) == "table" then
    for key, v in pairs(p.toggles) do
      local i = tonumber(tostring(key):match("^t(%d+)$"))
      if i then call(N.toggle, veh, i, v == true) end
    end
  end
  if type(p.extras) == "table" then
    for key, v in pairs(p.extras) do
      local i = tonumber(tostring(key):match("^e(%d+)$"))
      -- setVehicleExtra: 0 = on, 1 = off.
      if i and call(N.extraExists, veh, i) then call(N.setExtra, veh, i, v and 0 or 1) end
    end
  end
  if type(p.neon) == "table" then
    for key, v in pairs(p.neon) do
      local i = tonumber(tostring(key):match("^n(%d+)$"))
      if i then call(N.setNeonOn, veh, i, v == true) end
    end
  end
  if type(p.neonColor) == "table" then call(N.setNeonColour, veh, p.neonColor.r or 255, p.neonColor.g or 255, p.neonColor.b or 255) end
  if type(p.smokeColor) == "table" then call(N.setSmoke, veh, p.smokeColor.r or 255, p.smokeColor.g or 255, p.smokeColor.b or 255) end
  if p.livery then call(N.setLivery, veh, p.livery) end
  if p.engineHealth then call(N.setEngine, veh, p.engineHealth + 0.0) end
  if p.bodyHealth then call(N.setBody, veh, p.bodyHealth + 0.0) end
  if p.fuel then call(N.setFuel, veh, p.fuel + 0.0) end
  if p.dirt then call(N.setDirt, veh, p.dirt + 0.0) end
  return true
end

---------------------------------------------------------------------------
-- Damage of a vehicle: health, broken windows and doors, burst tyres, dents.
-- Kept apart from its looks (server/vehicles.lua): read by the driver's game,
-- put back once by the game that simulates the vehicle.
---------------------------------------------------------------------------

local TYRES = { 0, 1, 2, 3, 4, 5, 45, 47 }

local function vlen(v) return v and math.sqrt((v.x or 0) ^ 2 + (v.y or 0) ^ 2 + (v.z or 0) ^ 2) or 0 end

-- Dents: the deformation the game reports at 30 points of the body (3 across,
-- 5 along, bottom and top: the grid of the well-known persistence scripts).
-- Points dented by more than 1 cm are kept.
local function dentPoints(veh)
  local okD, mn, mx = pcall(function() return getModelDimensions(getEntityModel(veh)) end)
  if not okD or not mn or not mx then return {} end
  local X, Y, Z = round((mx.x - mn.x) * 0.5, 2), round((mx.y - mn.y) * 0.5, 2), round((mx.z - mn.z) * 0.5, 2)
  local out = {}
  for _, y in ipairs({ Y, round(Y * 0.5, 2), 0.0, -round(Y * 0.5, 2), -Y }) do
    for _, x in ipairs({ -X, 0.0, X }) do
      for _, z in ipairs({ 0.0, Z }) do out[#out + 1] = { x = x, y = y, z = z } end
    end
  end
  return out
end

local function dentsOf(veh)
  local out = {}
  for _, o in ipairs(dentPoints(veh)) do
    local d = vlen(call({ "getVehicleDeformationAtPos" }, veh, o))
    if d > 0.01 then out[#out + 1] = { x = o.x, y = o.y, z = o.z, d = round(d, 3) } end
  end
  return out
end

-- How hard to hit to dent this model (its handling's deformation multiplier).
local function dentForce(veh)
  local m = call({ "getVehicleHandlingFloat" }, veh, "CHandlingData", "fDeformationDamageMult")
  if type(m) ~= "number" then return 20.0 end
  if m <= 0.55 then return 1000.0 elseif m <= 0.65 then return 400.0 elseif m <= 0.75 then return 200.0 end
  return 20.0
end

-- Puts the dents back. GTA has no way to set the shape of a body: like every
-- persistence script, the points are hit from outside (the point pushed out
-- x2) until each is as deep as saved. Only the points still too shallow (a
-- vehicle already dented, seen again: nothing to do), a pass every 2 frames
-- (about 1 s at most), and the vehicle hidden on this screen meanwhile, so
-- nobody sees the body being dented. Waits: call it from a thread.
local function depthAt(veh, p) return vlen(call({ "getVehicleDeformationAtPos" }, veh, { x = p.x, y = p.y, z = p.z })) end
local function putDentsBack(veh, list)
  local todo = {}
  for _, p in ipairs(list) do
    local want = Util.toNumber(p.d) or 0
    if want > 0 and depthAt(veh, p) < want * 0.9 then todo[#todo + 1] = p end
  end
  if #todo == 0 then return end
  local force = dentForce(veh)
  for _ = 1, 30 do
    if not doesEntityExist(veh) then break end
    local again = false
    for _, p in ipairs(todo) do
      local want = Util.toNumber(p.d) or 0
      if depthAt(veh, p) < want then
        call({ "setVehicleDamage" }, veh, p.x * 2.0, p.y * 2.0, p.z * 2.0, want * force, 1000.0, true)
        again = true
      end
    end
    if not again then break end
    lsmp.wait(0)
    lsmp.wait(0)
  end
end

-- Bumpers that fell off (0 front, 1 rear). GTA has no way to take one off
-- either: it is hit hard at its place until it falls (a few passes at most;
-- a model whose bumpers never fall keeps them).
local function bumperOff(veh, i) return call({ "isVehicleBumperBrokenOff" }, veh, i == 0) == true end
local function knockBumpers(veh, list)
  local okD, mn, mx = pcall(function() return getModelDimensions(getEntityModel(veh)) end)
  if not okD or not mn or not mx then return end
  local force = dentForce(veh) * 2.0
  for _, i in ipairs(list) do
    local y = i == 0 and mx.y or mn.y
    local z = mn.z + (mx.z - mn.z) * 0.3
    for _ = 1, 10 do
      if not doesEntityExist(veh) or bumperOff(veh, i) then break end
      call({ "setVehicleDamage" }, veh, 0.0, y * 1.5, z, force, 1000.0, true)
      lsmp.wait(0)
      lsmp.wait(0)
    end
  end
end

function Game.getVehicleDamage(veh)
  if not veh or veh == 0 or not doesEntityExist(veh) then return nil end
  local windows, doors, tyres, bumpers = {}, {}, {}, {}
  for i = 0, 7 do if call({ "isVehicleWindowIntact" }, veh, i) == false then windows[#windows + 1] = i end end
  for i = 0, 5 do if call({ "isVehicleDoorDamaged" }, veh, i) == true then doors[#doors + 1] = i end end
  for _, i in ipairs(TYRES) do if call({ "isVehicleTyreBurst" }, veh, i, false) == true then tyres[#tyres + 1] = i end end
  for i = 0, 1 do if bumperOff(veh, i) then bumpers[#bumpers + 1] = i end end
  local engine, body, tank = call(N.engine, veh), call(N.body, veh), call({ "getVehiclePetrolTankHealth" }, veh)
  return {
    engineHealth = engine and round(engine, 1) or nil, bodyHealth = body and round(body, 1) or nil,
    tankHealth = tank and round(tank, 1) or nil,
    windows = windows, doors = doors, tyres = tyres, bumpers = bumpers, deformation = dentsOf(veh),
  }
end

-- hidden: the vehicle is hidden on this screen while its body is put back
-- (dents, bumpers): nobody sees it being hit.
function Game.applyVehicleDamage(veh, d, hidden)
  if not veh or veh == 0 or type(d) ~= "table" then return false end
  local bumpers = {}
  for _, i in ipairs(type(d.bumpers) == "table" and d.bumpers or {}) do
    if (i == 0 or i == 1) and not bumperOff(veh, i) then bumpers[#bumpers + 1] = i end
  end
  local hiding = hidden == true
  if hiding then lsmp.createThread(function()
    while hiding and doesEntityExist(veh) do
      call({ "setEntityLocallyInvisible" }, veh)
      lsmp.wait(0)
    end
  end) end
  -- The body first (it takes body health), then the health values.
  -- (In a thread: putting the body back takes up to 1-2 s.)
  local ok, err = pcall(function()
    putDentsBack(veh, type(d.deformation) == "table" and d.deformation or {})
    if #bumpers > 0 then knockBumpers(veh, bumpers) end
  end)
  if hiding then lsmp.wait(0) end
  hiding = false
  if not ok then error(err, 0) end
  if not doesEntityExist(veh) then return false end
  for _, i in ipairs(type(d.windows) == "table" and d.windows or {}) do call({ "smashVehicleWindow" }, veh, i) end
  for _, i in ipairs(type(d.doors) == "table" and d.doors or {}) do call({ "setVehicleDoorBroken" }, veh, i, true) end
  for _, i in ipairs(type(d.tyres) == "table" and d.tyres or {}) do call({ "setVehicleTyreBurst" }, veh, i, true, 1000.0) end
  if d.engineHealth then call(N.setEngine, veh, d.engineHealth + 0.0) end
  if d.bodyHealth then call(N.setBody, veh, d.bodyHealth + 0.0) end
  if d.tankHealth then call({ "setVehiclePetrolTankHealth" }, veh, d.tankHealth + 0.0) end
  return true
end

-- Vehicles spawned by RLX carry their properties in meta: they are
-- applied as soon as they appear on this client.
local applied = {}
local function applyMeta(netId, entity)
  local props = lsmp.getEntityMeta(netId, "rlx:props")
  local plate = lsmp.getEntityMeta(netId, "rlx:plate")
  if not props and not plate then return end
  local veh = entity or lsmp.getEntityFromNetId(netId)
  if not veh or veh == 0 then return end
  if type(props) == "table" then Game.setVehicleProperties(veh, props) end
  if plate then setVehicleNumberPlateText(veh, tostring(plate)) end
  applied[netId] = true
end

-- The damage of owned vehicles (meta "rlx:damage", kept by the server):
-- - every game that sees the vehicle puts it back (dents, windows, doors,
--   tyres). Putting it back is harmless when it is already there: a dent is
--   hit again only while it is shallower than saved;
-- - the game that SIMULATES the vehicle (LS:MP owner, driven or parked)
--   reports its damage when it changes: the server's copy stays the real one
--   (a crash, a repair by a mechanic, shots on a parked car).
local plated = {}   -- [netId] = handle: owned vehicles streamed in here
local lastSig = {}  -- [netId] = damage signature last reported

local function damageSig(veh)
  local n = 0
  for i = 0, 7 do if call({ "isVehicleWindowIntact" }, veh, i) == false then n = n + 1 end end
  for i = 0, 5 do if call({ "isVehicleDoorDamaged" }, veh, i) == true then n = n + 10 end end
  for _, i in ipairs(TYRES) do if call({ "isVehicleTyreBurst" }, veh, i, false) == true then n = n + 100 end end
  for i = 0, 1 do if bumperOff(veh, i) then n = n + 1000 end end
  local e, b, k = call(N.engine, veh), call(N.body, veh), call({ "getVehiclePetrolTankHealth" }, veh)
  return math.floor((e or 1000) / 10) .. ":" .. math.floor((b or 1000) / 10) .. ":" .. math.floor((k or 1000) / 25) .. ":" .. n
end

-- A vehicle put back after a restart (meta "rlx:restore" = its saved place,
-- set by the server for 2 minutes): the game that simulates it turns it the
-- way it was parked, as long as nobody has moved it.
local function restorePlace(netId, veh)
  local okR, r = pcall(lsmp.getEntityMeta, netId, "rlx:restore")
  if not okR or type(r) ~= "table" or not Util.toNumber(r.h) then return end
  local okO, owner = pcall(function() return lsmp.getEntityOwner(netId) end)
  if not (okO and owner == Client.me) then return end
  local c = getEntityCoords(veh, true)
  if not c or Util.distance(c, r) > 3.0 or (call({ "getEntitySpeed" }, veh) or 0) > 0.5 then return end
  local h = call({ "getEntityHeading" }, veh) or 0
  if math.abs(((h - r.h + 180) % 360) - 180) > 2 then call({ "setEntityHeading" }, veh, r.h + 0.0) end
end
local function settlePlace(netId, entity)
  local okR, r = pcall(lsmp.getEntityMeta, netId, "rlx:restore")
  if not okR or type(r) ~= "table" then return end
  local veh = entity or lsmp.getEntityFromNetId(netId)
  if not veh or veh == 0 then return end
  lsmp.createThread(function()
    lsmp.wait(300)
    if doesEntityExist(veh) then pcall(restorePlace, netId, veh) end
  end)
end

local busy = {} -- [netId] = true while the damage is being put back
local function applyDamageMeta(netId, entity, fresh)
  local veh = entity or lsmp.getEntityFromNetId(netId)
  if not veh or veh == 0 or busy[netId] then return end
  busy[netId] = true
  local okD, d = pcall(lsmp.getEntityMeta, netId, "rlx:damage")
  -- Just appeared with dents to put back: hidden on this screen from the
  -- start (not seen smooth for a moment, then dented).
  local hide = fresh == true and okD and type(d) == "table" and type(d.deformation) == "table" and #d.deformation > 0
  if hide then
    lsmp.createThread(function()
      while hide and doesEntityExist(veh) do
        call({ "setEntityLocallyInvisible" }, veh)
        lsmp.wait(0)
      end
    end)
  end
  lsmp.createThread(function()
    lsmp.wait(300)
    if doesEntityExist(veh) then
      if okD and type(d) == "table" then
        local ok, err = pcall(Game.applyVehicleDamage, veh, d, hide)
        if not ok then lsmp.warn("[RLX] vehicle damage: " .. tostring(err)) end
        if doesEntityExist(veh) then lastSig[netId] = damageSig(veh) end
      end
    end
    hide = false
    busy[netId] = nil
  end)
end

lsmp.on("entityStreamIn", function(netId, entity)
  if not isEntityAVehicle(entity) then return end
  applyMeta(netId, entity)
  local okP, plate = pcall(lsmp.getEntityMeta, netId, "rlx:plate")
  if okP and type(plate) == "string" then
    plated[netId] = entity
    settlePlace(netId, entity)
    applyDamageMeta(netId, entity, true)
  end
end)
lsmp.on("entityAdopt", function(netId)
  local okP, plate = pcall(lsmp.getEntityMeta, netId, "rlx:plate")
  if okP and type(plate) == "string" then
    settlePlace(netId)
    applyDamageMeta(netId)
  end
end)
-- New damage reported by the game that simulates it: put it here too.
lsmp.on("metaChange", function(_, netId, _, value)
  if type(value) == "table" and plated[netId] then
    local okO, owner = pcall(function() return lsmp.getEntityOwner(netId) end)
    if not (okO and owner == Client.me) then applyDamageMeta(netId, plated[netId]) end
  end
end, { scope = "entity", key = "rlx:damage" })

lsmp.createThread(function()
  while true do
    lsmp.wait(3000)
    if Client.data then
      for netId, veh in pairs(plated) do
        if not doesEntityExist(veh) then
          plated[netId], lastSig[netId] = nil, nil
        else
          local okO, owner = pcall(function() return lsmp.getEntityOwner(netId) end)
          if okO and owner == Client.me then
            local sig = damageSig(veh)
            if lastSig[netId] == nil then
              lastSig[netId] = sig
            elseif sig ~= lastSig[netId] then
              lastSig[netId] = sig
              local dmg = Game.getVehicleDamage(veh)
              if dmg then lsmp.emitServer("rlx:vehicleDamage", netId, dmg) end
            end
          end
        end
      end
    end
  end
end)
lsmp.on("entityStreamOut", function(netId) plated[netId], lastSig[netId] = nil, nil end)
lsmp.on("entityStreamOut", function(netId) applied[netId] = nil end)
lsmp.on("metaChange", function(scope, target, key)
  if key == "rlx:props" and target then applyMeta(target) end
end, { scope = "entity", key = "rlx:props" })

-- The server asks for a vehicle's properties (garage: store).
lsmp.onCall("rlx:getVehicleProps", function(netId)
  local veh = netId and lsmp.getEntityFromNetId(netId) or CurrentVehicle(playerPedId())
  if not veh or veh == 0 then return nil end
  -- The looks and the damage (windows, doors, tyres, dents): stored, it comes
  -- out of the garage as it went in.
  local props = Game.getVehicleProperties(veh)
  local okD, dmg = pcall(Game.getVehicleDamage, veh)
  if type(props) == "table" and okD and type(dmg) == "table" then
    for k, v in pairs(dmg) do props[k] = v end
  end
  return props
end)

---------------------------------------------------------------------------
-- Nearby players and vehicles
---------------------------------------------------------------------------

-- The closest player (not yourself), and their distance.
function Game.getClosestPlayer(maxDistance)
  local c = getEntityCoords(playerPedId(), true)
  local best, bestD
  for _, id in ipairs(lsmp.getPlayers()) do
    if id ~= Client.me then
      local ped = lsmp.getPlayerPed(id)
      if ped and ped ~= 0 then
        local d = Util.distance(c, getEntityCoords(ped, true))
        if (not maxDistance or d <= maxDistance) and (not bestD or d < bestD) then best, bestD = id, d end
      end
    end
  end
  return best, bestD
end

function Game.getPlayersInArea(radius, coords)
  local c = coords or getEntityCoords(playerPedId(), true)
  local out = {}
  for _, id in ipairs(lsmp.getPlayers()) do
    if id ~= Client.me then
      local ped = lsmp.getPlayerPed(id)
      if ped and ped ~= 0 and Util.distance(c, getEntityCoords(ped, true)) <= (radius or 5.0) then out[#out + 1] = id end
    end
  end
  return out
end

local function netIdOf(veh)
  if not veh or veh == 0 then return nil end
  if type(lsmp.getNetIdFromEntity) == "function" then
    local ok, id = pcall(lsmp.getNetIdFromEntity, veh)
    if ok and id then return id end
  end
  for _, netId in ipairs(Util.entitiesInRadius(getEntityCoords(veh, true), 3.0, { types = { "vehicle" } })) do
    if lsmp.getEntityFromNetId(netId) == veh then return netId end
  end
  return nil
end

-- The vehicle you are in, otherwise the closest one: its netId.
-- Traffic cars also go through the game (getClosestVehicle).
function Game.getClosestVehicle(maxDistance)
  local ped = playerPedId()
  local veh = CurrentVehicle(ped)
  if veh ~= 0 then
    local id = netIdOf(veh)
    if id then return id end
  end
  local c = getEntityCoords(ped, true)
  local r = maxDistance or 5.0
  local id = Util.closestEntity(c, { types = { "vehicle" }, maxRadius = r })
  if id then return id end
  local ok, near = pcall(function() return getClosestVehicle(c.x, c.y, c.z, r + 0.0, 0, 70) end)
  if ok and near and near ~= 0 then return netIdOf(near) end
  return nil
end

-- The vehicle stash in reach: "glovebox:<plate>" sitting in an owned
-- vehicle, "trunk:<plate>" standing behind one of them, otherwise nil.
function Game.getVehicleStash()
  local s = Config.Stashes or {}
  if not Modules.on("stashes") then return nil end
  local ped = playerPedId()
  local veh = CurrentVehicle(ped)
  local any = s.trunks and s.trunks.anyVehicle
  if veh ~= 0 then
    if not (s.gloveboxes and s.gloveboxes.enabled) then return nil end
    local id = netIdOf(veh)
    local plate = id and lsmp.getEntityMeta(id, "rlx:plate")
    if plate then return "glovebox:" .. tostring(plate) end
    if id and any then return "vglovebox:" .. id end
    return nil
  end
  if not (s.trunks and s.trunks.enabled) then return nil end
  local c = getEntityCoords(ped, true)
  local best, bestD
  for _, netId in ipairs(Util.entitiesInRadius(c, 8.0, { types = { "vehicle" } })) do
    local plate = lsmp.getEntityMeta(netId, "rlx:plate")
    local h = (plate or any) and lsmp.getEntityFromNetId(netId)
    if h and h ~= 0 then
      -- The back of the vehicle: the bottom of its bounding box, a bit behind.
      local mn = call({ "getModelDimensions" }, getEntityModel(h))
      local back = (Util.isVec(mn) and mn.y or -2.4) - 0.5
      local rear = call({ "getOffsetFromEntityInWorldCoords" }, h, 0.0, back, 0.0)
      local d = Util.isVec(rear) and Util.distance(c, rear) or math.huge
      if d <= 1.8 and (not bestD or d < bestD) then
        best, bestD = plate and ("trunk:" .. tostring(plate)) or ("vtrunk:" .. netId), d
      end
    end
  end
  return best
end

-- The server asks which vehicle to aim at (/dv with no vehicle found by the server).
-- A netId; or, for a traffic car LS:MP does not synchronize
-- (it only exists in this game), { x, y, z }: the server will then ask
-- the game to remove it (rlx:dvCleanup).
lsmp.onCall("rlx:dvTarget", function(maxDistance)
  local r = Util.toNumber(maxDistance) or 6.0
  local id = Game.getClosestVehicle(r)
  if id then return id end
  local ped = playerPedId()
  local veh = CurrentVehicle(ped)
  if veh == 0 then
    local c = getEntityCoords(ped, true)
    veh = call({ "getClosestVehicle" }, c.x, c.y, c.z, r + 0.0, 0, 70) or 0
  end
  if veh ~= 0 and doesEntityExist(veh) then
    local p = getEntityCoords(veh, true)
    return { x = p.x + 0.0, y = p.y + 0.0, z = p.z + 0.0 }
  end
  return nil
end)

-- After /dv: traffic cars are created by a player's game; the server
-- deletes their network entity, but the game may keep its
-- car. DELETE_VEHICLE has no effect under LS:MP (pointer): it is
-- removed with CLEAR_AREA_OF_VEHICLES, around it only.
-- list = { { x, y, z, model }, ... }; returns the number of vehicles left.
local function clearAt(x, y, z, r)
  if call({ "clearAreaOfVehicles" }, x, y, z, r, false, false, false, false, false, false, 0) == nil then
    call({ "clearAreaOfVehicles" }, x, y, z, r, false, false, false, false, false, false)
  end
end

local function findVehicle(x, y, z, model)
  local v = call({ "getClosestVehicle" }, x, y, z, 3.0, model or 0, 70)
  if (not v or v == 0) and model then v = call({ "getClosestVehicle" }, x, y, z, 3.0, model, 127) end
  return v and v ~= 0 and doesEntityExist(v) and v or nil
end

lsmp.onCall("rlx:dvCleanup", function(list)
  if type(list) ~= "table" or #list == 0 then return 0 end
  lsmp.wait(800)
  local ped = playerPedId()
  local left = 0
  for _, e in ipairs(list) do
    local x, y, z, model = Util.toNumber(e.x), Util.toNumber(e.y), Util.toNumber(e.z), Util.toInt(e.model)
    local veh = x and findVehicle(x, y, z, model)
    if veh then
      if CurrentVehicle(ped) == veh then clearPedTasksImmediately(ped) end
      local c = getEntityCoords(veh, true)
      -- (setEntityAsMissionEntity: LS:MP requires false for the scope option;
      -- useless here, traffic is not a mission entity.)
      clearAt(c.x, c.y, c.z, 1.5)
      lsmp.wait(100)
      if doesEntityExist(veh) then left = left + 1 end
    end
  end
  return left
end)

---------------------------------------------------------------------------
-- Models and animations
---------------------------------------------------------------------------

function Game.requestModel(model, timeoutMs)
  local hash = type(model) == "string" and getHashKey(model) or model
  if not isModelInCdimage(hash) then return false end
  requestModel(hash)
  local t = 0
  while not hasModelLoaded(hash) and t < (timeoutMs or 5000) do lsmp.wait(10); t = t + 10 end
  return hasModelLoaded(hash)
end

function Game.requestAnimDict(dict, timeoutMs)
  requestAnimDict(dict)
  local t = 0
  while not hasAnimDictLoaded(dict) and t < (timeoutMs or 5000) do lsmp.wait(10); t = t + 10 end
  return hasAnimDictLoaded(dict)
end

-- opts = { flag (49 = upper body, looped), duration (ms, -1 = endless), blendIn, blendOut }
function Game.playAnim(dict, clip, opts)
  opts = opts or {}
  if not Game.requestAnimDict(dict) then return false end
  taskPlayAnim(playerPedId(), dict, clip, opts.blendIn or 8.0, opts.blendOut or -8.0, opts.duration or -1, opts.flag or 49, 0.0, false, false, false)
  return true
end

function Game.stopAnim()
  clearPedTasks(playerPedId())
  return true
end

---------------------------------------------------------------------------
-- Actions asked by the server
---------------------------------------------------------------------------

local frozen = false
lsmp.onServer("rlx:freeze", function()
  frozen = not frozen
  freezeEntityPosition(playerPedId(), frozen)
  Client.notify(frozen and L("frozen_on") or L("frozen_off"), "warning")
end)

lsmp.onServer("rlx:fixVehicle", function()
  local veh = CurrentVehicle(playerPedId())
  if veh == 0 then return Client.notify(L("no_vehicle"), "error") end
  setVehicleFixed(veh)
  setVehicleEngineHealth(veh, 1000.0)
  setVehicleDirtLevel(veh, 0.0)
  Client.notify(L("cmd_done"), "success")
end)

lsmp.onServer("rlx:statusDamage", function(amount)
  local ped = playerPedId()
  local hp = getEntityHealth(ped)
  if hp > 0 then setEntityHealth(ped, math.max(0, hp - (Util.toInt(amount) or 0)), 0) end
end)
