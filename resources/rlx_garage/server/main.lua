-- RLX Garage: garages and impound (shared/config.lua), on RLX's owned
-- vehicles (RLX.AddVehicle, RLX.SpawnOwnedVehicle, RLX.StoreVehicle).

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "The impound fee.",
  societies = "The company that cashes the impound fee.",
  vehicles = "Takes out and puts away the vehicles.",
})

local T = RLX.Translator(Locales)

local garageLabel = {}
for _, g in ipairs(Garages) do garageLabel[g.id] = g.label end

-- Does a vehicle that is "out" still exist in the world?
local function inWorld(v)
  local netId = RLX.GetSpawnedVehicle(v.plate)
  return netId ~= nil and lsmp.entityExists(netId)
end

-- Is the spawn spot free?
-- (RLX.IsSpotFree handles the signature differences between LS:MP versions.)
local function spotFree(spot)
  return RLX.IsSpotFree({ x = spot.x, y = spot.y, z = spot.z }, GarageConfig.spotRadius or 3.0) ~= false
end

local function vehicleLabel(v) return (v.model or "?"):upper() end

-- true once the vehicle is out, false otherwise (told why).
local function takeOut(source, xPlayer, v, spot, where)
  if not spotFree(spot) then xPlayer.showNotification(T("spot_taken"), "error"); return false end
  local netId, err = RLX.SpawnOwnedVehicle(v.plate, spot, { owner = source, warp = true, heading = spot.heading })
  if not netId then xPlayer.showNotification(tostring(err), "error"); return false end
  if where then RLX.SetVehicleGarage(v.plate, where, false) end
  -- (No message: the player is put at the wheel.)
  return true
end

local function openGarage(source, garage)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  local list = xPlayer.getVehicles() or {}
  local items = {}
  for _, v in ipairs(list) do
    local here = GarageConfig.anyGarage or v.garage == garage.id or v.garage == ""
    if v.stored and here then
      items[#items + 1] = { label = vehicleLabel(v), rightLabel = v.plate, value = v.plate, description = T("stored") }
    elseif GarageConfig.showOthers then
      local why = v.stored and T("elsewhere", garageLabel[v.garage] or v.garage) or (inWorld(v) and T("out") or T("impounded"))
      items[#items + 1] = { label = vehicleLabel(v), rightLabel = v.plate, disabled = true, description = why }
    end
  end
  if #items == 0 then return xPlayer.showNotification(T("empty"), "info") end
  local plate = RLX.OpenMenu(source, { title = garage.label, subtitle = T("my_vehicles"), items = items })
  if not plate then return end
  local v = RLX.GetVehicle(plate)
  if not v or v.owner ~= xPlayer.citizenid or not v.stored then return end
  takeOut(source, xPlayer, v, garage.spawn, garage.id)
end

local function storeVehicle(source, garage)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  local ped = lsmp.getPlayerPed(source)
  local netId = ped and lsmp.getVehiclePedIsIn(ped)
  if not netId then return xPlayer.showNotification(T("not_in_vehicle"), "error") end
  local plate = RLX.GetVehiclePlate(netId)
  local v = plate and RLX.GetVehicle(plate)
  if not v or v.owner ~= xPlayer.citizenid then return xPlayer.showNotification(T("not_yours"), "error") end
  local props = RLX.GetVehicleProperties(source, netId)
  RLX.StoreVehicle(plate, props, garage.id)
  -- (No message: the vehicle goes away.)
end

local function openImpound(source, impound)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  local items = {}
  for _, v in ipairs(xPlayer.getVehicles() or {}) do
    if not v.stored then
      if inWorld(v) then
        items[#items + 1] = { label = vehicleLabel(v), rightLabel = v.plate, disabled = true, description = T("still_out") }
      else
        items[#items + 1] = { label = vehicleLabel(v), rightLabel = v.plate, value = v.plate, description = T("fee", impound.fee) }
      end
    end
  end
  if #items == 0 then return xPlayer.showNotification(T("empty"), "info") end
  local plate = RLX.OpenMenu(source, { title = impound.label, subtitle = T("fee", impound.fee), items = items })
  if not plate then return end
  local v = RLX.GetVehicle(plate)
  if not v or v.owner ~= xPlayer.citizenid or v.stored then return end
  -- (It may have come back in the world while the menu was open.)
  if inWorld(v) then return xPlayer.showNotification(T("still_out"), "info") end
  if not spotFree(impound.spawn) then return xPlayer.showNotification(T("spot_taken"), "error") end
  local account = impound.account or "bank"
  if impound.fee > 0 and not xPlayer.removeAccountMoney(account, impound.fee, "impound:" .. plate) then
    return xPlayer.showNotification(T("no_money"), "error")
  end
  if takeOut(source, xPlayer, v, impound.spawn, nil) then
    -- The company cashes the fee once the vehicle is really out.
    if impound.fee > 0 and impound.society then RLX.AddSocietyMoney(impound.society, impound.fee, "impound:" .. plate) end
    xPlayer.showNotification(T("recovered", vehicleLabel(v)), "success")
  elseif impound.fee > 0 and not xPlayer.addAccountMoney(account, impound.fee, "impound-refund") then
    -- They left meanwhile: refunded all the same.
    RLX.AddAccountMoneyOffline(xPlayer.citizenid, account, impound.fee, "impound-refund")
  end
end

for _, g in ipairs(Garages) do
  RLX.AddPoint({
    id = "garage_" .. g.id, coords = g.point, radius = 1.6, text = T("open_garage"),
    marker = { type = 36, size = { x = 0.8, y = 0.8, z = 0.8 }, color = { r = 61, g = 139, b = 255, a = 160 }, rotate = true, offsetZ = 0.0 },
  }, function(source, action) if action == "press" then openGarage(source, g) end end)
  RLX.AddPoint({
    id = "garage_store_" .. g.id, coords = g.store, radius = 3.0, text = T("store_here"),
    marker = { type = 1, size = { x = 3.0, y = 3.0, z = 0.4 }, color = { r = 255, g = 90, b = 95, a = 110 } },
  }, function(source, action) if action == "press" then storeVehicle(source, g) end end)
  RLX.AddBlip({ id = "garage_" .. g.id, coords = g.point, sprite = 357, color = 3, scale = 0.7, label = g.label })
end

for _, imp in ipairs(Impounds) do
  RLX.AddPoint({
    id = "impound_" .. imp.id, coords = imp.point, radius = 1.6, text = T("open_impound"),
    marker = { type = 36, size = { x = 0.8, y = 0.8, z = 0.8 }, color = { r = 255, g = 176, b = 32, a = 160 }, rotate = true, offsetZ = 0.0 },
  }, function(source, action) if action == "press" then openImpound(source, imp) end end)
  RLX.AddBlip({ id = "impound_" .. imp.id, coords = imp.point, sprite = 67, color = 47, scale = 0.7, label = imp.label })
end
