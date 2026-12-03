-- RLX Vehicle Keys (client): L key, and the "locked" state of each
-- vehicle (entity meta) applied by every player who sees it.

if lsmp.gameType() ~= "MP" then return end

-- Under LS:MP, getVehiclePedIsIn(ped, false) also returns the last vehicle, even on foot.
local function vehicleOf(ped) if not isPedInAnyVehicle(ped, false) then return 0 end return getVehiclePedIsIn(ped, false) end


local function apply(netId, handle)
  local veh = handle or lsmp.getEntityFromNetId(netId)
  if not veh or veh == 0 then return end
  local locked = lsmp.getEntityMeta(netId, "rlx:locked") == true
  setVehicleDoorsLocked(veh, locked and 2 or 1)
  pcall(function() setVehicleDoorsLockedForAllPlayers(veh, locked) end)
end

lsmp.on("entityStreamIn", function(netId, entity)
  if isEntityAVehicle(entity) then apply(netId, entity) end
end)
lsmp.on("metaChange", function(scope, target, key)
  if key == "rlx:locked" and target then apply(target) end
end, { scope = "entity", key = "rlx:locked" })

-- Beep, lights and key fob.
local function fob(netId)
  local veh = netId and lsmp.getEntityFromNetId(netId)
  local ped = playerPedId()
  if vehicleOf(ped) == 0 then RLX.PlayAnim("anim@mp_player_intmenu@key_fob@", "fob_click", { flag = 48, duration = 1200 }) end
  pcall(function() playSoundFrontend(-1, "Remote_Control_Fob", "PI_Menu_Sounds", true) end)
  if veh and veh ~= 0 then
    lsmp.createThread(function()
      for _ = 1, 2 do
        pcall(setVehicleLights, veh, 2)
        lsmp.wait(150)
        pcall(setVehicleLights, veh, 0)
        lsmp.wait(150)
      end
    end)
  end
end
lsmp.onServer("rlx_vehiclekeys:fob", fob)

-- The key: action "lock" of the player's settings (L by default).
RLX.OnKey("lock", function()
  if not RLX.IsPlayerLoaded() or RLX.IsDead() then return end
  lsmp.createThread(function()
    local netId = RLX.GetClosestVehicle(KeysConfig.distance)
    if not netId then return end
    local res = lsmp.callServer("rlx_vehiclekeys:toggle", netId)
    if res then fob(netId) end
  end)
end)
