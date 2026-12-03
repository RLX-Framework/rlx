-- RLX Vehicle (client): seatbelt (B) and vehicle menu (F7).
-- The seatbelt state is announced to the other client resources
-- (lsmp.on("rlx_vehicle:seatbelt", function(on) end), for the HUD).

if lsmp.gameType() ~= "MP" then return end

-- Under LS:MP, getVehiclePedIsIn(ped, false) also returns the last vehicle, even on foot.
local function vehicleOf(ped) if not isPedInAnyVehicle(ped, false) then return 0 end return getVehiclePedIsIn(ped, false) end


local T = RLX.Translator(Locales)

-- Keys: actions "seatbelt" and "vehmenu" of the player's settings (RLX.OnKey).

---------------------------------------------------------------------------
-- Seatbelt
---------------------------------------------------------------------------

local belt = false
local lastSpeed, lastVel = 0, nil

local function setBelt(on)
  if belt == on then return end
  belt = on
  lsmp.emit("rlx_vehicle:seatbelt", on)
end

local function beltable(veh)
  local ok, class = pcall(getVehicleClass, veh)
  return not (ok and VehicleConfig.seatbelt.noBelt[class])
end

RLX.OnKey("seatbelt", function()
  if not VehicleConfig.seatbelt.enabled or RLX.IsDead() then return end
  local veh = vehicleOf(playerPedId())
  if veh == 0 or not beltable(veh) then return end
  setBelt(not belt)
  -- (No message: the click and the HUD say it.)
  pcall(function() playSoundFrontend(-1, belt and "NAV_UP_DOWN" or "NAV_LEFT_RIGHT", "HUD_FRONTEND_DEFAULT_SOUNDSET", true) end)
end)

local flyFlag, flyPed = nil, nil
lsmp.onTick(function()
  local cfg = VehicleConfig.seatbelt
  if not cfg.enabled then return end
  local ped = playerPedId()
  local veh = vehicleOf(ped)
  if veh == 0 or not beltable(veh) then
    if belt then setBelt(false) end
    lastSpeed, lastVel = 0, nil
    return
  end
  -- GTA's windshield ejection (config flag 32) when unbuckled.
  local fly = cfg.nativeEject ~= false and not belt
  if fly ~= flyFlag or ped ~= flyPed then
    flyFlag, flyPed = fly, ped
    pcall(function() setPedConfigFlag(ped, 32, fly) end)
  end
  if belt then
    disableControlAction(0, 75, true) -- sortir
    if isDisabledControlJustPressed(0, 75) then RLX.ShowNotification(T("belt_first"), "warning", 1500) end
  end
  -- Crash: the speed drops at once. Without a seatbelt, ejected.
  local speed = (getEntitySpeed(veh) or 0) * 3.6
  if not belt and lastSpeed > cfg.ejectSpeed and speed < lastSpeed * 0.55 and lastVel then
    -- 1) GTA's own windshield ejection (config flag 32, set above) throws the
    --    ped out in ragdoll: nothing more to do.
    -- 2) Otherwise, the usual seatbelt method: the body
    --    leaves from its own seat (lowered a little) with the speed the car
    --    had before the crash, in ragdoll. The game's physics then takes it
    --    through the windshield and stops it against what is in front: a wall
    --    stops it (no teleport in front of the hood, which went through walls).
    local okDim, mn, mx = pcall(function() return getModelDimensions(getEntityModel(veh)) end)
    local v = lastVel
    local hurt = math.min(80, math.floor(lastSpeed / 2))
    lastSpeed, lastVel = 0, nil
    pcall(function() smashVehicleWindow(veh, 6) end) -- the windshield
    -- Safety net: a wall between the body and the car (inside a building):
    -- put back beside the car.
    local function unstick()
      lsmp.wait(1500)
      if not doesEntityExist(veh) or isPedInAnyVehicle(ped, false) then return end
      pcall(function()
        local a = getOffsetFromEntityInWorldCoords(veh, 0.0, 0.0, 0.6)
        local b = getEntityCoords(ped, true)
        local probe = startExpensiveSynchronousShapeTestLosProbe(a, { x = b.x, y = b.y, z = b.z + 0.3 }, 1, veh, 7)
        local _, hit = getShapeTestResult(probe)
        if hit == true or hit == 1 then
          local side = getOffsetFromEntityInWorldCoords(veh, -((okDim and mx and mx.x or 1.0) + 1.0), 0.0, 0.5)
          setEntityCoords(ped, side.x, side.y, side.z, false, false, false, false)
        end
      end)
    end
    lsmp.createThread(function()
      lsmp.wait(0); lsmp.wait(0)
      if not isPedInAnyVehicle(ped, false) then
        pcall(function() applyDamageToPed(ped, hurt, false) end)
        unstick()
        return
      end
      local p = getEntityCoords(ped, true)
      setEntityCoords(ped, p.x, p.y, p.z - 0.47, true, true, true, false)
      setEntityVelocity(ped, v.x + 0.0, v.y + 0.0, v.z + 0.0)
      lsmp.wait(0)
      local n = math.sqrt(v.x * v.x + v.y * v.y)
      local dir = n > 0.1 and { x = v.x / n, y = v.y / n, z = 0.0 } or nil
      RLX.Ragdoll(5000, { velocity = { x = v.x, y = v.y, z = math.max(v.z, 0.0) + 1.0 }, direction = dir })
      pcall(function() applyDamageToPed(ped, hurt, false) end)
      unstick()
    end)
    return
  end
  lastSpeed = speed
  lastVel = getEntityVelocity(veh)
end)

---------------------------------------------------------------------------
-- Vehicle menu
---------------------------------------------------------------------------

local function isDriver(veh) return getPedInVehicleSeat(veh, -1) == playerPedId() end
local limiter = false

local function doorsMenu(veh)
  while true do
    local items = {}
    for door = 0, 5 do
      local open = (getVehicleDoorAngleRatio(veh, door) or 0) > 0.1
      items[#items + 1] = { label = T("door" .. door), rightLabel = open and T("open") or T("closed"), value = door + 1 }
    end
    local v = RLX.OpenMenu({ title = T("doors"), items = items, keepInput = true })
    if not v or vehicleOf(playerPedId()) ~= veh then return end
    local door = v - 1
    if (getVehicleDoorAngleRatio(veh, door) or 0) > 0.1 then setVehicleDoorShut(veh, door, false)
    else setVehicleDoorOpen(veh, door, false, false) end
  end
end

local windows = {}
local function windowsMenu(veh)
  while true do
    local items = {}
    for w = 0, 3 do
      items[#items + 1] = { label = T("door" .. w), rightLabel = windows[w] and T("down") or T("up"), value = w + 1 }
    end
    local v = RLX.OpenMenu({ title = T("windows"), items = items, keepInput = true })
    if not v or vehicleOf(playerPedId()) ~= veh then return end
    local w = v - 1
    windows[w] = not windows[w]
    if windows[w] then rollDownWindow(veh, w) else rollUpWindow(veh, w) end
  end
end

local function seatsMenu(veh)
  local items = {}
  for seat = -1, 2 do
    items[#items + 1] = { label = T("seat" .. (seat == -1 and "_1" or seat)), value = seat + 2, disabled = not isVehicleSeatFree(veh, seat, false) }
  end
  local v = RLX.OpenMenu({ title = T("seats"), items = items, keepInput = true })
  if not v or vehicleOf(playerPedId()) ~= veh then return end
  local seat = v - 2
  if not isVehicleSeatFree(veh, seat, false) then return RLX.ShowNotification(T("taken"), "error") end
  setPedIntoVehicle(playerPedId(), veh, seat)
end

local function openMenu()
  local ped = playerPedId()
  local veh = vehicleOf(ped)
  if veh == 0 then return end
  while vehicleOf(ped) == veh do
    local running = getIsVehicleEngineRunning(veh)
    local items = {
      { label = T("engine"), rightLabel = running and T("on") or T("off"), value = "engine", disabled = not isDriver(veh) },
      { label = T("doors"), value = "doors" },
      { label = T("windows"), value = "windows" },
      { label = T("seats"), value = "seats" },
      { label = T("limiter"), rightLabel = limiter and T("on") or T("off"), value = "limiter", disabled = not isDriver(veh) },
    }
    local choice = RLX.OpenMenu({ title = T("title"), items = items, keepInput = true })
    if not choice or vehicleOf(ped) ~= veh then return end
    if choice == "engine" then
      if not isDriver(veh) then RLX.ShowNotification(T("not_driver"), "error")
      else setVehicleEngineOn(veh, not running, false, true) end
    elseif choice == "doors" then doorsMenu(veh)
    elseif choice == "windows" then windowsMenu(veh)
    elseif choice == "seats" then seatsMenu(veh); return
    elseif choice == "limiter" then
      limiter = not limiter
      if limiter then
        local s = getEntitySpeed(veh) or 0
        setVehicleMaxSpeed(veh, math.max(s, 5.0))
        RLX.ShowNotification(T("limiter_on", math.floor(math.max(s, 5.0) * 3.6 + 0.5)), "info")
      else
        setVehicleMaxSpeed(veh, 0.0)
        RLX.ShowNotification(T("limiter_off"), "info")
      end
    end
  end
end

local menuBusy = false
RLX.OnKey("vehmenu", function()
  local cfg = VehicleConfig.menu
  if not cfg.enabled or menuBusy or not RLX.IsPlayerLoaded() or vehicleOf(playerPedId()) == 0 then return end
  menuBusy = true
  lsmp.createThread(function()
    local ok, err = pcall(openMenu)
    if not ok then lsmp.warn("[rlx_vehicle] menu: " .. tostring(err)) end
    menuBusy = false
  end)
end)

-- /vehmenu in the chat.
RLX.RegisterCommand("vehmenu", { help = T("menu_help") }, function()
  if not menuBusy then
    menuBusy = true
    local ok, err = pcall(openMenu)
    if not ok then lsmp.warn("[rlx_vehicle] menu: " .. tostring(err)) end
    menuBusy = false
  end
end)
