-- RLX Ambulance (client): distress key while unconscious (a line on the
-- death screen), treatments, uniform, seat in a vehicle.

if lsmp.gameType() ~= "MP" then return end

local T = RLX.Translator(Locales)
local C = AmbulanceConfig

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

---------------------------------------------------------------------------
-- Distress call (H by default, Esc > Settings > Key Bindings)
---------------------------------------------------------------------------

local dead, sentText = false, nil

local function hint()
  if not dead or not C.distress.enabled then return end
  lsmp.emit("rlx_death:hint", sentText or T("hint_distress", RLX.GetKeyLabel("distress") or "H"))
end

if C.distress.enabled then
  RLX.RegisterKeyAction("distress", T("key_distress"), "H", { en = "Character", fr = "Personnage" })
  RLX.OnKey("distress", function()
    if not dead or not RLX.IsDead() then return end
    RLX.TriggerServerEvent("rlx_ambulance:distress")
  end)
end

lsmp.on("rlx:dead", function() dead = true; hint() end)
lsmp.on("rlx:alive", function() dead, sentText = false, nil end)
lsmp.on("rlx:playerLogout", function() dead, sentText = false, nil end)

lsmp.onServer("rlx_ambulance:distressSent", function(n)
  n = tonumber(n) or 0
  sentText = n > 0 and T("hint_sent", n) or T("hint_nobody")
  hint()
end)

---------------------------------------------------------------------------
-- Treatments, uniform, vehicle seat
---------------------------------------------------------------------------

-- amount: health points (100 = all of it). GTA counts 100 (dead) to max.
lsmp.onServer("rlx_ambulance:heal", function(amount)
  local ped = playerPedId()
  local max = getEntityMaxHealth(ped)
  local h = getEntityHealth(ped)
  local add = math.floor((max - 100) * math.min(100, tonumber(amount) or 0) / 100)
  setEntityHealth(ped, math.min(max, h + add), 0)
  native("clearPedBloodDamage", ped)
  RLX.ShowNotification(T("healed_by"), "success")
end)

lsmp.onCall("rlx_ambulance:health", function()
  local ped = playerPedId()
  local max, h = getEntityMaxHealth(ped), getEntityHealth(ped)
  return { pct = math.max(0, (h - 100) / math.max(1, max - 100) * 100) }
end)

-- Server seats: 0 = driver, 1.. = passengers; game seats: -1 = driver.
lsmp.onServer("rlx_ambulance:seat", function(netId, seat)
  local veh = lsmp.getEntityFromNetId(netId)
  if not veh or veh == 0 then return end
  native("setPedIntoVehicle", playerPedId(), veh, (tonumber(seat) or 1) - 1)
end)

lsmp.onServer("rlx_ambulance:leave", function()
  local ped = playerPedId()
  if not isPedInAnyVehicle(ped, false) then return end
  native("taskLeaveVehicle", ped, getVehiclePedIsIn(ped, false), 16)
end)
