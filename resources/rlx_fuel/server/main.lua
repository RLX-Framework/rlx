-- RLX Fuel (server): the fuel level of each vehicle (entity meta
-- "rlx:fuel"), refuels, the jerry can.
--
-- API for other server resources:
--   lsmp.call("rlx_fuel:get", netId) -> 0..100 | nil
--   lsmp.call("rlx_fuel:set", netId, 0..100)

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Fuel is paid.",
  items = "The jerry can.",
})

local T = RLX.Translator(Locales)

local function getFuel(netId) return tonumber(lsmp.getEntityMeta(netId, "rlx:fuel")) end

-- The level of owned vehicles is kept (resource storage),
-- and given back when they leave the garage again.
local function saveFor(netId, v)
  local plate = RLX.GetVehiclePlate(netId)
  if plate then pcall(lsmp.storage.set, "fuel:" .. plate, v) end
end

local function setFuel(netId, v)
  if not netId or not lsmp.entityExists(netId) then return false end
  v = math.max(0, math.min(100, tonumber(v) or 0))
  v = math.floor(v * 10 + 0.5) / 10
  lsmp.setEntityMeta(netId, "rlx:fuel", v)
  saveFor(netId, v)
  return true
end

RLX.On("vehicleSpawned", function(plate, netId)
  local ok, saved = pcall(lsmp.storage.get, "fuel:" .. tostring(plate))
  setFuel(netId, ok and tonumber(saved) or 100)
end)
RLX.On("vehicleRemoved", function(plate) pcall(lsmp.storage.delete, "fuel:" .. tostring(plate)) end)

-- The driver tells how full the tank is (only decreases, except the first time).
lsmp.onCall("rlx_fuel:report", function(source, netId, value)
  netId, value = math.tointeger(netId), tonumber(value)
  if not netId or not value or not lsmp.entityExists(netId) then return false end
  local ped = lsmp.getPlayerPed(source)
  if not ped or lsmp.getVehiclePedIsIn(ped) ~= netId then return false end
  local current = getFuel(netId)
  if current and value > current + 0.5 then return false end
  return setFuel(netId, value)
end)

local function accounts()
  local labels = {}
  for _, a in ipairs(RLX.GetAccounts() or {}) do labels[a.name] = a.label end
  local out = {}
  for _, acc in ipairs(FuelConfig.payment) do out[#out + 1] = { label = labels[acc] or acc, value = acc } end
  return out
end

-- A refuel: the vehicle closest to the pump (or to the player).
local function refuel(source, where)
  local x = RLX.GetPlayer(source)
  if not x then return end
  -- Refuelling is done on foot, next to the pump.
  local ped = lsmp.getPlayerPed(source)
  if ped and lsmp.getVehiclePedIsIn(ped) then return x.showNotification(T("on_foot"), "error") end
  local netId = where and RLX.GetClosestVehicle(where, 6.0)
  if not netId then return x.showNotification(T("no_vehicle"), "error") end
  local fuel = getFuel(netId) or 50
  local missing = math.floor(100 - fuel)
  if missing < 1 then return x.showNotification(T("full"), "info") end
  local a = RLX.Input(source, { title = T("refuel"), submit = T("refuel"), fields = {
    { name = "amount", label = T("how_much", missing), type = "number", default = missing, min = 1, max = missing, required = true },
    { name = "account", label = T("payment"), type = "select", options = accounts() },
  } })
  local amount = a and math.tointeger(tonumber(a.amount))
  if not amount or amount < 1 then return end
  amount = math.min(amount, missing)
  local allowed = false
  for _, acc in ipairs(FuelConfig.payment) do if acc == a.account then allowed = true end end
  if not allowed then return end
  local price = amount * FuelConfig.pricePerPercent
  if not x.removeAccountMoney(a.account, price, "fuel") then return x.showNotification(T("no_money"), "error") end
  local ok = RLX.ProgressBar(source, { label = T("refueling"), duration = math.max(2000, amount * 120), anim = { dict = "timetable@gardener@filling_can", clip = "gar_ig_5_filling_can" } })
  if not ok or not lsmp.entityExists(netId) then
    -- The money back, even if they left meanwhile.
    if not x.addAccountMoney(a.account, price, "fuel-refund") then
      RLX.AddAccountMoneyOffline(x.citizenid, a.account, price, "fuel-refund")
    end
    return
  end
  setFuel(netId, (getFuel(netId) or fuel) + amount)
  x.showNotification(T("done", amount, price), "success")
  lsmp.emit("rlx_fuel:refueled", source, netId, amount, price)
end

local function buyCan(source)
  local x = RLX.GetPlayer(source)
  local c = FuelConfig.jerrycan
  if not x then return end
  if not x.canCarryItem(c.item, 1) then return x.showNotification(T("too_heavy"), "error") end
  local ok, why = RLX.Transaction(function(tx)
    tx.removeMoney(source, c.price, "fuel:jerrycan")
    tx.addItem(source, c.item, 1)
  end)
  if not ok then
    local poor = RLX.GetLastError() == "not_enough_money"
    return x.showNotification(poor and T("no_money") or why or "?", "error")
  end
  x.showNotification(T("can_bought"), "success")
end

-- The scenery pumps (Alt, rlx_target).
RLX.AddTarget({ id = "pump", label = T("refuel"), type = "object", models = FuelConfig.pumpModels, distance = 3.0, order = 10 },
  function(source, info) refuel(source, info.coords) end)
RLX.AddTarget({ id = "pump_can", label = T("buy_can", FuelConfig.jerrycan.price), type = "object", models = FuelConfig.pumpModels, distance = 3.0, order = 20 },
  function(source) buyCan(source) end)

-- Without targeting: one point per station.
for i, s in ipairs(FuelConfig.stations) do
  if FuelConfig.points then
    RLX.AddPoint({ id = "fuel_" .. i, coords = s, radius = 8.0, text = T("pump"), marker = false, onFoot = true },
      function(source, action)
        if action ~= "press" then return end
        local x = RLX.GetPlayer(source)
        if x and x.coords then refuel(source, x.coords) end
      end)
  end
  if FuelConfig.blips then
    RLX.AddBlip({ id = "fuel_" .. i, coords = s, sprite = 361, color = 1, scale = 0.6, label = T("station") })
  end
end

-- Jerry can: on the closest vehicle.
RLX.RegisterUsableItem(FuelConfig.jerrycan.item, function(source, item)
  local x = RLX.GetPlayer(source)
  local netId = x and x.coords and RLX.GetClosestVehicle(x.coords, 4.0)
  if not netId then return x and x.showNotification(T("no_vehicle"), "error") end
  if not RLX.ProgressBar(source, { label = T("refueling"), duration = 4000, anim = { dict = "timetable@gardener@filling_can", clip = "gar_ig_5_filling_can" } }) then return end
  -- The vehicle is gone: the can stays full.
  if not lsmp.entityExists(netId) then return x.showNotification(T("no_vehicle"), "error") end
  if not x.removeItem(FuelConfig.jerrycan.item, 1, item.slot) then return end
  setFuel(netId, (getFuel(netId) or 0) + FuelConfig.jerrycan.amount)
  x.showNotification(T("can_used"), "success")
end)

lsmp.onCall("rlx_fuel:get", function(caller, netId) if caller ~= nil then return nil end return getFuel(math.tointeger(netId)) end)
lsmp.onCall("rlx_fuel:set", function(caller, netId, v) if caller ~= nil then return nil end return setFuel(math.tointeger(netId), v) end)
