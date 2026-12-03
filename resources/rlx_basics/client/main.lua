-- RLX Basics (client): effects of the basic items.

if lsmp.gameType() ~= "MP" then return end

-- Under LS:MP, getVehiclePedIsIn(ped, false) also returns the last vehicle, even on foot.
local function vehicleOf(ped) if not isPedInAnyVehicle(ped, false) then return 0 end return getVehiclePedIsIn(ped, false) end

-- Eaten or drunk (the progress bar already showed it): a small GTA sound.
lsmp.onServer("rlx_basics:consume", function()
  pcall(function() playSoundFrontend(-1, "PICK_UP", "HUD_FRONTEND_DEFAULT_SOUNDSET", true) end)
end)

-- A bulletproof vest put on: full armor.
lsmp.onServer("rlx_basics:armor", function(n)
  pcall(function() setPedArmour(playerPedId(), math.tointeger(tonumber(n)) or 100) end)
end)

lsmp.onServer("rlx_basics:bandage", function()
  local ped = playerPedId()
  local max = getEntityMaxHealth(ped)
  setEntityHealth(ped, math.min(max, getEntityHealth(ped) + 40), 0)
end)

-- /screendemo: the wall the camera looks at (within 25 m), for the server.
-- The screen is projected from 0.3 m in front of the wall, into it.
lsmp.onCall("rlx_basics:wallSpot", function()
  local hit = RLX.RaycastCamera(25.0, { entity = false })
  if type(hit) ~= "table" or not hit.hit or type(hit.normal) ~= "table" then return nil end
  local n, p = hit.normal, hit.position
  return {
    position = { x = p.x + n.x * 0.3, y = p.y + n.y * 0.3, z = p.z + n.z * 0.3 },
    direction = { x = -n.x, y = -n.y, z = -n.z },
  }
end)

-- Repairs the vehicle you are in, or the closest one (6 m).
lsmp.onCall("rlx_basics:repair", function()
  local ped = playerPedId()
  local veh = vehicleOf(ped)
  if veh == 0 then
    local netId = RLX.GetClosestVehicle(6.0)
    veh = netId and lsmp.getEntityFromNetId(netId) or 0
  end
  if not veh or veh == 0 then return false end
  setVehicleFixed(veh)
  setVehicleEngineHealth(veh, 1000.0)
  return true
end)
