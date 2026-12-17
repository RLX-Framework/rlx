-- RLX HUD: right of the minimap, the job and gang with their grade and round
-- gauges (health, armor, hunger, thirst, stress, voice); money in the game HUD; and, if enabled: speedometer,
-- fuel and seatbelt in a vehicle, street and direction, voice range,
-- player IDs above heads (while holding Home), the minimap moved to the corner of an
-- ultrawide screen, GTA's own street and vehicle names hidden.
-- Uses only RLX's public API: replace it with your HUD if you want.

if lsmp.gameType() ~= "MP" then return end

-- Under LS:MP, getVehiclePedIsIn(ped, false) also returns the last vehicle, even on foot.
local function vehicleOf(ped) if not isPedInAnyVehicle(ped, false) then return 0 end return getVehiclePedIsIn(ped, false) end


local PAGE_URL = "rsc://rlx_hud/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 5 }), PAGE_URL)
local function T() return Locales[RLX.GetLocale() or "en"] or Locales.en end

local onPageLoad -- set at the end: everything sent again once the page is there
page:on("load", function()
  page:emit("init", { position = HudConfig.statusPosition, texts = T(), lang = RLX.GetLocale() or "en" })
  if onPageLoad then onPageLoad() end
end)

-- Money: the accounts marked hud = "wallet" or "bank" in the core config.
local function money()
  if not HudConfig.money then return end
  local d, shared = RLX.GetPlayerData(), RLX.GetShared()
  if not d or not shared then return end
  local wallet, bank = 0, 0
  for _, def in ipairs(shared.accounts or {}) do
    for _, a in ipairs(d.accounts) do
      if a.name == def.name then
        if def.hud == "wallet" then wallet = wallet + a.money elseif def.hud == "bank" then bank = bank + a.money end
      end
    end
  end
  -- In our panel, not in GTA's HUD (its cash is hidden: HudConfig.hideGameHud).
  local labels = {}
  for _, def in ipairs(shared.accounts or {}) do if def.hud then labels[def.hud] = labels[def.hud] or def.label end end
  page:emit("money", { cash = wallet, bank = bank, cashLabel = labels.wallet, bankLabel = labels.bank })
end

-- Gauges: the statuses marked hud = true.
local function status()
  if not HudConfig.status then return end
  local d, shared = RLX.GetPlayerData(), RLX.GetShared()
  if not d or not shared or type(shared.statuses) ~= "table" then page:emit("status", nil); return end
  local list = {}
  for name, def in pairs(shared.statuses) do
    if def.hud then
      local v = tonumber(d.metadata[name]) or def.default
      list[#list + 1] = { name = name, label = def.label, color = def.color, value = v, min = def.min, max = def.max, inverse = def.inverse }
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  page:emit("status", list)
end

-- Job and gang, with their grade (and the duty of jobs that have one).
local function identity()
  local d, shared = RLX.GetPlayerData(), RLX.GetShared()
  if not d then page:emit("identity", nil); return end
  -- Always shown, even without a job or a gang.
  local id = {}
  local j = d.job
  if HudConfig.job ~= false and j then
    local def = shared and shared.jobs and shared.jobs[j.name]
    id.job = j.label or j.name
    -- The grade under it, unless it only repeats the job ("Unemployed").
    id.grade = j.grade_label ~= id.job and j.grade_label or nil
    id.hasDuty = def ~= nil and def.duty ~= false and j.name ~= (RLX.GetConfig("DefaultJob") or {}).name
    id.onDuty = j.onDuty == true
  end
  local g = d.gang
  if HudConfig.gang ~= false then
    local none = not g or not g.name or g.name == (RLX.GetConfig("DefaultGang") or {}).name
    if none then id.gang, id.noGang = T().no_gang or "No gang", true
    else id.gang, id.gangGrade = g.label or g.name, g.grade_label end
  end
  page:emit("identity", id)
end

local loaded = false
lsmp.on("rlx:playerLoaded", function() loaded = true; money(); status(); identity() end)
lsmp.on("rlx:setJob", identity)
lsmp.on("rlx:setGang", identity)
lsmp.on("rlx:setAccountMoney", money)
lsmp.on("rlx:sharedChanged", function() money(); status(); identity() end)
lsmp.on("rlx:setMeta", function(key)
  local shared = RLX.GetShared()
  if shared and shared.statuses and shared.statuses[key] then status() end
end)
lsmp.on("rlx:playerLogout", function()
  loaded = false
  page:emit("money", nil)
  page:emit("status", nil)
  page:emit("identity", nil)
  page:emit("vitals", nil)
  page:emit("vehicle", { hidden = true })
  page:emit("street", nil)
  page:emit("ammo", false)
end)

---------------------------------------------------------------------------
-- Vehicle, street, voice
---------------------------------------------------------------------------

-- Game natives by name, looked up once (missing in a build: false).
local nativeLookup = {}
local function native(name, ...)
  local ok, f = true, nativeLookup[name]
  if f == nil then
    local okL, g = pcall(function() return _ENV[name] end)
    f = okL and type(g) == "function" and g or false
    nativeLookup[name] = f
  end
  if not ok or type(f) ~= "function" then return nil end
  local res = table.pack(pcall(f, ...))
  if not res[1] then return nil end
  return table.unpack(res, 2, res.n)
end

local belt = false
lsmp.on("rlx_vehicle:seatbelt", function(on) belt = on == true end)

local DIRS = { "N", "NO", "O", "SO", "S", "SE", "E", "NE" }
local lastVeh, lastStreet, lastVehAt, lastVitals = nil, nil, 0, nil

---------------------------------------------------------------------------
-- Minimap and game HUD (LS:MP lsmp.hud, recent clients)
---------------------------------------------------------------------------

-- Each function looked up once, safely (absent on older clients).
local hudApi = {}
for _, name in ipairs({ "setMinimapRect", "getMinimapRect", "setComponentVisible" }) do
  local ok, f = pcall(function() return lsmp.hud[name] end)
  if ok and type(f) == "function" then hudApi[name] = f end
end

-- HudConfig.minimap: "game" (where GTA puts it: on an ultrawide screen,
-- inside the centered 16:9 band), "edge" (the bottom-left corner of the
-- real screen, same size), or a rectangle { x, y, width, height }.
local function placeMinimap()
  local want = HudConfig.minimap
  if not hudApi.setMinimapRect or want == nil or want == "game" then return end
  local rect = type(want) == "table" and want or nil
  if want == "edge" then
    local okS, screen = pcall(lsmp.getGameScreen)
    local aspect = (okS and type(screen) == "table" and screen.width and screen.height and screen.width / screen.height) or native("getAspectRatio", false) or (16 / 9)
    -- 16:9 or narrower: GTA's own place is already the corner.
    if aspect <= 16 / 9 + 0.01 then return end
    -- LS:MP's own example: the corner of the real screen, the game's proportions.
    rect = { x = 0.01, y = 0.79, width = 0.15 * (16 / 9) / aspect, height = 0.189 }
  end
  if rect then
    local ok, done = pcall(hudApi.setMinimapRect, rect)
    if not ok or not done then lsmp.warn("[rlx_hud] minimap: " .. tostring(ok and lsmp.getLastError() or done)) end
  end
end

-- Parts of GTA's HUD we replace (street, vehicle name...): hidden.
local function ammoHud()
  if not HudConfig.ammo then return false end
  local w = RLX.GetConfig("Weapons")
  return type(w) == "table" and w.mode == "items"
end

local function hideGameHud()
  if not hudApi.setComponentVisible then return end
  local list = {}
  for _, name in ipairs(HudConfig.hideGameHud or {}) do list[#list + 1] = name end
  -- Our ammo counter replaces GTA's weapon icon.
  if ammoHud() then list[#list + 1] = "weaponIcon" end
  for _, name in ipairs(list) do
    local ok, done = pcall(hudApi.setComponentVisible, name, false)
    if not ok or not done then lsmp.warn("[rlx_hud] HUD component " .. tostring(name) .. ": " .. tostring(ok and lsmp.getLastError() or done)) end
  end
end

lsmp.createThread(function()
  lsmp.wait(500)
  placeMinimap()
  hideGameHud()
end)

-- Where the game's minimap is. Recent clients say it exactly
-- (lsmp.hud.getMinimapRect, health bars included). Otherwise: GTA draws its HUD
-- in a 16:9 zone in the center of the screen (on ultrawide too), shifted by
-- the safe zone chosen by the player; our HUD aligns itself on it.
local lastLayout = nil
local function layout()
  if hudApi.getMinimapRect then
    local ok, r = pcall(hudApi.getMinimapRect)
    if ok and type(r) == "table" and r.width and r.mode == "minimap" then
      local l = { left = r.x, width = r.width, top = r.y, bottom = math.max(0, 1 - r.y - r.height) }
      local key = string.format("%.4f:%.4f:%.4f:%.4f", l.left, l.width, l.top, l.bottom)
      if key ~= lastLayout then lastLayout = key; page:emit("layout", l) end
      return
    end
  end
  local aspect = native("getAspectRatio", false) or (16 / 9)
  local safe = native("getSafeZoneSize") or 1.0
  local hudAspect = math.min(aspect, 16 / 9)
  local frac = hudAspect / aspect                -- share of the width covered by the HUD
  local offset = (1 - frac) / 2                  -- empty band on the left (screen wider than 16:9)
  local margin = (1 - safe) * 0.5
  local width = frac / (4 * hudAspect)
  local height = 1 / 5.674
  local l = { left = offset + margin * frac, width = width, top = 1 - margin - height, bottom = margin }
  local key = string.format("%.4f:%.4f:%.4f", l.left, l.width, l.top)
  if key ~= lastLayout then lastLayout = key; page:emit("layout", l) end
end

local function fuelOf(veh)
  local ok, netId = pcall(lsmp.getNetIdFromEntity, veh)
  local v = ok and netId and tonumber(lsmp.getEntityMeta(netId, "rlx:fuel"))
  return v -- nil: rlx_fuel missing (gauge hidden)
end

lsmp.createThread(function()
  local n = 0
  while true do
    lsmp.wait(150)
    n = n + 1
    -- Sent again from time to time: the page may have loaded after the first send.
    if n % 200 == 1 then lastLayout = nil end
    if n % 20 == 1 then layout() end
    local dead = loaded and RLX.IsDead()
    if loaded and HudConfig.vehicle and dead then
      -- Dead: the speedometer goes right away.
      if lastVeh ~= "none" then lastVeh, lastVehAt = "none", lsmp.getTickCount(); page:emit("vehicle", { hidden = true }) end
    end
    -- Health and armor (GTA: a ped's health goes from 100, dead, to its max).
    if loaded and HudConfig.vitals ~= false and n % 2 == 0 then
      local ped = playerPedId()
      local hp, max = native("getEntityHealth", ped) or 0, native("getEntityMaxHealth", ped) or 200
      local health = dead and 0 or math.floor(math.max(0, math.min(100, (hp - 100) / math.max(1, max - 100) * 100)) + 0.5)
      local armor = math.floor(math.max(0, math.min(100, native("getPedArmour", ped) or 0)) + 0.5)
      local key = health .. ":" .. armor
      if key ~= lastVitals then lastVitals = key; page:emit("vitals", { health = health, armor = armor }) end
    end
    if loaded and not dead then
      local ped = playerPedId()
      if HudConfig.vehicle then
        local veh = vehicleOf(ped)
        local info = { hidden = true }
        -- Only the driver sees the speedometer (HudConfig.passengers to show it to everyone).
        if veh ~= 0 and not HudConfig.passengers and getPedInVehicleSeat(veh, -1) ~= ped then veh = 0 end
        if veh ~= 0 then
          local mps = native("getEntitySpeed", veh) or 0
          local speed = HudConfig.speedUnit == "mph" and mps * 2.236936 or mps * 3.6
          local fuel = fuelOf(veh)
          info = {
            speed = math.floor(speed + 0.5), unit = HudConfig.speedUnit == "mph" and "mph" or "km/h",
            fuel = fuel and math.floor(fuel + 0.5) or nil, belt = belt,
          }
        end
        local key = info.hidden and "none" or (info.speed .. ":" .. tostring(info.fuel) .. ":" .. tostring(info.belt))
        -- Sent when it changes, and every 2 s no matter what.
        local now = lsmp.getTickCount()
        if key ~= lastVeh or now - lastVehAt > 2000 then lastVeh, lastVehAt = key, now; page:emit("vehicle", info) end
      end
      if HudConfig.street then
        local p = getEntityCoords(ped, true)
        local s1, s2 = native("getStreetNameAtCoord", p.x, p.y, p.z)
        local street = s1 and native("getStreetNameFromHashKey", s1) or ""
        local cross = s2 and s2 ~= 0 and native("getStreetNameFromHashKey", s2) or nil
        local zone = native("getNameOfZone", p.x, p.y, p.z)
        local zoneLabel = zone and native("getLabelText", zone) or ""
        local h = getEntityHeading(ped) or 0
        local dir = DIRS[math.floor(((h + 22.5) % 360) / 45) + 1]
        local text = (street ~= "" and street or zoneLabel) .. (cross and cross ~= "" and (" / " .. cross) or "")
        local line = { dir = dir, street = text, zone = street ~= "" and zoneLabel or "" }
        local k = dir .. text .. line.zone
        if k ~= lastStreet then lastStreet = k; page:emit("street", line) end
      end
    end
  end
end)

-- The weapon in hand (weapons as items): RLX announces it with the local
-- event "rlx:weaponState" ({ label, kind, ammo, clip, spare } or false).
local function pushAmmo(state)
  if not ammoHud() then return end
  if type(state) ~= "table" or RLX.IsDead() then page:emit("ammo", false); return end
  page:emit("ammo", { label = tostring(state.label or ""), ammo = math.tointeger(state.ammo) or 0, spare = math.tointeger(state.spare) or -1, kind = tostring(state.kind or "gun") })
end
lsmp.on("rlx:weaponState", pushAmmo)
lsmp.on("rlx:playerLoaded", function() lsmp.createThread(function() pushAmmo(RLX.GetWeaponState()) end) end)
lsmp.on("rlx:dead", function() page:emit("ammo", false) end)
lsmp.on("rlx:alive", function() lsmp.createThread(function() pushAmmo(RLX.GetWeaponState()) end) end)

-- Voice: rlx_voice announces the range and radio; the engine says who is talking.
local voice = { mode = nil, radio = nil, talking = false }
local function pushVoice() if HudConfig.voice then page:emit("voice", voice) end end
-- proximity = false: LS:MP refuses the 3D voice on this server (shown dimmed).
lsmp.on("rlx_voice:mode", function(mode, label, proximity) voice.mode = label or mode; voice.off = proximity == false; pushVoice() end)
lsmp.on("rlx_voice:radio", function(freq) voice.radio = freq; pushVoice() end)
lsmp.on("voiceStart", function(pid) if pid == lsmp.getLocalPlayer() then voice.talking = true; pushVoice() end end)
lsmp.on("voiceStop", function(pid) if pid == lsmp.getLocalPlayer() then voice.talking = false; pushVoice() end end)

---------------------------------------------------------------------------
-- IDs above heads (while holding the key)
---------------------------------------------------------------------------

-- The key: action "ids" of the player's settings (held; Home by default).

local function toScreen(x, y, z)
  local ok, s = pcall(lsmp.worldToScreen, { x = x, y = y, z = z })
  if ok and s then return s end
  return nil
end

lsmp.onTick(function()
  local cfg = HudConfig.ids
  if not cfg or not cfg.enabled or not loaded then return end
  if not RLX.IsKeyDown("ids") then return end
  if cfg.permission then
    local ok, allowed = pcall(function() return lsmp.perms.has(cfg.permission) end)
    if not ok or not allowed then return end
  end
  local me = getEntityCoords(playerPedId(), true)
  for _, id in ipairs(lsmp.getPlayers()) do
    local ped = lsmp.getPlayerPed(id)
    if ped and ped ~= 0 then
      local p = getEntityCoords(ped, true)
      local dx, dy, dz = p.x - me.x, p.y - me.y, p.z - me.z
      if dx * dx + dy * dy + dz * dz <= cfg.distance * cfg.distance then
        local s = toScreen(p.x, p.y, p.z + 1.1)
        if s and s.onScreen then
          local okT, talking = pcall(function() return lsmp.voice.isPlayerTalking(id) end)
          talking = okT and talking
          setTextFont(4)
          setTextScale(0.0, 0.42)
          if talking then setTextColour(120, 200, 255, 230) else setTextColour(255, 255, 255, 230) end
          setTextCentre(true)
          setTextOutline()
          beginTextCommandDisplayText("STRING")
          addTextComponentSubstringPlayerName(tostring(id))
          endTextCommandDisplayText(s.x, s.y)
        end
      end
    end
  end
end)

-- Resource started while the player is already in game.
if RLX.IsPlayerLoaded() then loaded = true; money(); status(); identity() end
-- The page may load after the first sends: send everything again then.
onPageLoad = function() if loaded then lastVitals, lastLayout = nil, nil; money(); status(); identity(); pushVoice() end end

-- The Rockstar Editor: LS:MP keeps it (its natives are closed to resources);
-- we can only hide its recording indicator, every frame.
local hideReplay = (function() local ok, f = pcall(function() return lsmp.hud.hideReplayRecordingThisFrame end); return ok and type(f) == "function" and f or nil end)()
if hideReplay and HudConfig.hideReplay ~= false then
  lsmp.onTick(function() pcall(hideReplay) end)
end

RLX.RegisterProvider("hud")
