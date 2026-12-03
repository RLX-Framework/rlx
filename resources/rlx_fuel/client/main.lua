-- RLX Fuel (client). GTA has no fuel: getVehicleFuelLevel and
-- getVehicleCurrentRpm are not GTA natives, so LS:MP does not have them.
-- So the level is kept by the script: the entity meta "rlx:fuel"
-- (0 to 100), which the driver lowers depending on speed and
-- throttle, and which everyone reads (HUD, other resources:
-- lsmp.getEntityMeta(netId, "rlx:fuel")).

if lsmp.gameType() ~= "MP" then return end

-- Under LS:MP, getVehiclePedIsIn(ped, false) also returns the last vehicle, even on foot.
local function vehicleOf(ped) if not isPedInAnyVehicle(ped, false) then return 0 end return getVehiclePedIsIn(ped, false) end

local function metaFuel(netId) return netId and tonumber(lsmp.getEntityMeta(netId, "rlx:fuel")) or nil end

-- Game natives by name, looked up once (missing in a build: false).
local nativeLookup = {}
local function native(name, ...)
  local ok, f = true, nativeLookup[name]
  if f == nil then
    local okL, g = pcall(function() return _ENV[name] end)
    f = okL and type(g) == "function" and g or false
    nativeLookup[name] = f
  end
  if ok and type(f) == "function" then return pcall(f, ...) end
  return false
end

local function classFactor(veh)
  local ok, class = pcall(getVehicleClass, veh)
  local f = ok and FuelConfig.classes[class]
  return f == nil and 1.0 or f
end

local empty = false -- the driven vehicle is out of fuel

lsmp.createThread(function()
  local level, lastSent, lastNet, lastSentAt = nil, nil, nil, 0
  while true do
    lsmp.wait(1000)
    local ped = playerPedId()
    local veh = RLX.IsPlayerLoaded() and vehicleOf(ped) or 0
    if veh ~= 0 and getPedInVehicleSeat(veh, -1) == ped and classFactor(veh) > 0 then
      local okNet, netId = pcall(lsmp.getNetIdFromEntity, veh)
      netId = okNet and netId or nil
      if netId ~= lastNet then
        lastNet, lastSent = netId, nil
        level = metaFuel(netId)
        if not level then
          -- Never seen (traffic, /car): a random level, reported right away.
          level = math.random(FuelConfig.startMin, FuelConfig.startMax) + 0.0
        end
      else
        local m = metaFuel(netId)
        -- A refuel (or another resource) changed the level.
        if m and (not level or math.abs(m - level) > 1.5) then level = m; lastSent = m end
      end
      if level and getIsVehicleEngineRunning(veh) then
        local speed = math.min((getEntitySpeed(veh) or 0) / 40.0, 1.0)
        local throttle = (isControlPressed(0, 71) or isDisabledControlPressed(0, 71)) and 1.0 or 0.0
        local load = math.min(1.0, 0.65 * throttle + 0.45 * speed)
        level = math.max(0, level - (FuelConfig.idle + (FuelConfig.full - FuelConfig.idle) * load) * classFactor(veh))
      end
      empty = level ~= nil and level <= 0
      native("setVehicleUndriveable", veh, empty)
      -- Reported when it moved by 1 %, or every 15 s.
      local now = lsmp.getTickCount()
      if netId and level and (not lastSent or math.abs(lastSent - level) >= 1 or now - lastSentAt > 15000) then
        lastSent, lastSentAt = level, now
        lsmp.callServer("rlx_fuel:report", netId, level)
      end
    else
      lastNet, empty = nil, false
    end
  end
end)

-- Out of fuel: no more throttle, engine off.
lsmp.onTick(function()
  if not empty then return end
  local veh = vehicleOf(playerPedId())
  if veh == 0 then empty = false; return end
  disableControlAction(0, 71, true)
  if getIsVehicleEngineRunning(veh) then setVehicleEngineOn(veh, false, true, true) end
end)
