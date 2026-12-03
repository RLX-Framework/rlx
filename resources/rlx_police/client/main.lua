-- RLX Police (client): cuffs and escort effects, vehicle seat, uniform,
-- vest, road objects placement, gunshots heard, jail countdown.

if lsmp.gameType() ~= "MP" then return end

local T = RLX.Translator(Locales)
local C = PoliceConfig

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

local function hash(name)
  local ok, h = native("getHashKey", name)
  return ok and h or name
end

---------------------------------------------------------------------------
-- Cuffs: animation, no weapons, no running, no getting into vehicles.
---------------------------------------------------------------------------

local cuffed = false
-- Shoot, aim, melee, jump, sprint, enter a vehicle, weapon wheel, cover.
local BLOCKED = { 24, 25, 140, 141, 142, 257, 263, 22, 21, 23, 37, 44 }

lsmp.onServer("rlx_police:cuffed", function(state)
  cuffed = state == true
  local ped = playerPedId()
  native("setEnableHandcuffs", ped, cuffed)
  if cuffed then
    native("setCurrentPedWeapon", ped, hash("WEAPON_UNARMED"), true)
    RLX.PlayAnim("mp_arresting", "idle", { flag = 49 })
  else
    RLX.StopAnim()
  end
end)

lsmp.onTick(function()
  if not cuffed then return end
  for _, c in ipairs(BLOCKED) do disableControlAction(0, c, true) end
end)

-- The animation can be interrupted (fall, vehicle): play it again.
lsmp.createThread(function()
  while true do
    lsmp.wait(2000)
    if cuffed and not RLX.IsDead() then
      local ok, playing = native("isEntityPlayingAnim", playerPedId(), "mp_arresting", "idle", 3)
      if ok and not playing then RLX.PlayAnim("mp_arresting", "idle", { flag = 49 }) end
    end
  end
end)

---------------------------------------------------------------------------
-- Escort: held next to the officer.
---------------------------------------------------------------------------

local escortBy = nil

local function detach()
  native("detachEntity", playerPedId(), true, false)
end

lsmp.onServer("rlx_police:escort", function(officer)
  escortBy = math.tointeger(officer)
  if not escortBy then detach() end
end)

lsmp.createThread(function()
  local attachedTo = nil
  while true do
    lsmp.wait(250)
    local ped = playerPedId()
    local other = escortBy and lsmp.getPlayerPed(escortBy)
    if other and other ~= 0 and not isPedInAnyVehicle(ped, false) and not isPedInAnyVehicle(other, false) then
      if attachedTo ~= other then
        native("attachEntityToEntity", ped, other, 11816, 0.54, 0.54, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
        attachedTo = other
      end
    elseif attachedTo then
      detach()
      attachedTo = nil
    end
  end
end)

---------------------------------------------------------------------------
-- Vehicle seat, uniform, vest
---------------------------------------------------------------------------

-- Server seats: 0 = driver, 1.. = passengers; game seats: -1 = driver.
lsmp.onServer("rlx_police:seat", function(netId, seat)
  local veh = lsmp.getEntityFromNetId(netId)
  if not veh or veh == 0 then return end
  detach()
  native("setPedIntoVehicle", playerPedId(), veh, (tonumber(seat) or 1) - 1)
end)

lsmp.onServer("rlx_police:leave", function()
  local ped = playerPedId()
  if not isPedInAnyVehicle(ped, false) then return end
  native("taskLeaveVehicle", ped, getVehiclePedIsIn(ped, false), 16)
end)

lsmp.onServer("rlx_police:armor", function(n) native("setPedArmour", playerPedId(), math.tointeger(tonumber(n)) or 100) end)

---------------------------------------------------------------------------
-- Road objects: the officer places the ghost, the server creates the prop.
---------------------------------------------------------------------------

lsmp.onServer("rlx_police:place", function(model)
  if type(model) ~= "string" or RLX.IsPlacing() then return end
  lsmp.createThread(function()
    local spot = RLX.PlaceObject(model, { maxDistance = 8 })
    if spot then RLX.TriggerServerEvent("rlx_police:placed", model, spot) end
  end)
end)

---------------------------------------------------------------------------
-- Gunshots heard: the server decides whether the police is told.
---------------------------------------------------------------------------

local ignored = {}
for _, w in ipairs((C.shots and C.shots.ignored) or {}) do ignored[hash(w)] = true end
local lastShot = 0

if C.shots and C.shots.enabled then
  lsmp.onTick(function()
    if not RLX.IsPlayerLoaded() then return end
    local ped = playerPedId()
    local ok, shooting = native("isPedShooting", ped)
    if not ok or not shooting then return end
    local now = lsmp.getTickCount()
    if now - lastShot < 5000 then return end
    local job = RLX.GetJob()
    if job and job.name == C.job and job.onDuty then return end
    local okW, weapon = native("getSelectedPedWeapon", ped)
    if okW and ignored[weapon] then return end
    lastShot = now
    RLX.TriggerServerEvent("rlx_police:shots")
  end)
end

---------------------------------------------------------------------------
-- Jail: the time left, at the top of the screen.
---------------------------------------------------------------------------

local jailEnd = nil

lsmp.onServer("rlx_police:jail", function(seconds)
  seconds = tonumber(seconds)
  jailEnd = seconds and (lsmp.getTickCount() + seconds * 1000) or nil
end)
lsmp.on("rlx:playerLogout", function() jailEnd = nil; cuffed = false; escortBy = nil end)

lsmp.onTick(function()
  if not jailEnd then return end
  local left = math.max(0, (jailEnd - lsmp.getTickCount()) / 1000)
  local text = T("jail_left", ("%d:%02d"):format(math.floor(left) // 60, math.floor(left) % 60))
  setTextFont(4)
  setTextScale(0.0, 0.55)
  setTextColour(255, 176, 32, 230)
  setTextCentre(true)
  setTextOutline()
  beginTextCommandDisplayText("STRING")
  addTextComponentSubstringPlayerName(text)
  endTextCommandDisplayText(0.5, 0.03)
end)
