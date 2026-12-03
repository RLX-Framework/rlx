-- RLX (client): what LS:MP offers on top (portrait in a render scene,
-- Discord presence, names above heads), on-screen cards, admin
-- noclip, and the list of targeting options (rlx_target).

if lsmp.gameType() ~= "MP" then return end

Extras = {}

-- A function of the LS:MP API if this version has it (lsmp.discord.setDetails...).
local function api(path)
  local ok, v = pcall(function()
    local t = lsmp
    for part in path:gmatch("[^%.]+") do
      t = t[part]
      if t == nil then return nil end
    end
    return t
  end)
  return ok and v or nil
end
Extras.api = api

---------------------------------------------------------------------------
-- Character portrait: a render scene (the game draws the ped alone,
-- off the player's screen), then the server keeps it (ID card,
-- character screen), much sharper than the game's "headshots".
---------------------------------------------------------------------------

local photoBusy = false
function Extras.takePhoto()
  local cfg = Config.Photos or {}
  local createScene = api("createScene")
  if not Modules.on("photos") then return false, E("photo_err_disabled") end
  if not createScene then return false, E("photo_err_noscene") end
  if not Client.data or Client.data.guest then return false, E("photo_err_nochar") end
  if photoBusy then return false, E("photo_err_busy") end
  photoBusy = true
  local ok, res = pcall(function()
    -- In Lua, failures come back as the second result (nil, code).
    local scene, code = createScene({ width = cfg.size or 256, height = cfg.size or 256, supersample = 2 })
    if not scene then return { err = "scene: " .. tostring(code or lsmp.getLastError() or "?") } end
    local shot, shotErr
    local okShot, err = pcall(function()
      local id, addErr = scene:addEntity(playerPedId(), {})
      if not id then shotErr = "ped: " .. tostring(addErr or lsmp.getLastError() or "?"); return end
      scene:setCamera({ position = { 0, 1.0, 0.62 }, lookAt = { 0, 0, 0.6 }, fov = 30 })
      shot, shotErr = scene:shot({ format = "webp", quality = cfg.quality or 80, dataUrl = true })
    end)
    pcall(function() scene:destroy() end)
    if not okShot then return { err = tostring(err) } end
    if type(shot) ~= "table" then return { err = "image: " .. tostring(shotErr or lsmp.getLastError() or "?") } end
    return shot
  end)
  photoBusy = false
  if not ok or type(res) ~= "table" or type(res.dataUrl) ~= "string" then
    local why = ok and type(res) == "table" and res.err or tostring(res)
    lsmp.warn("[RLX] portrait failed: " .. tostring(why))
    return false, why
  end
  local r, err = lsmp.callServer("rlx:savePhoto", res.dataUrl)
  if r and r.ok then return true end
  return false, (r and r.err) or err or "?"
end

local photoAfter = 0
local function photoSoon(delayMs)
  photoAfter = lsmp.getTickCount() + delayMs
  lsmp.createThread(function()
    lsmp.wait(delayMs + 50)
    if lsmp.getTickCount() < photoAfter then return end
    -- Right after a spawn the game may refuse a shot for a moment
    -- ("limit", "unavailable"): two more tries, 4 s apart.
    for _ = 1, 3 do
      local ok, why = Extras.takePhoto()
      if ok or not tostring(why):find("limit") and not tostring(why):find("unavailable") then return end
      lsmp.wait(4000)
      if lsmp.getTickCount() < photoAfter then return end
    end
  end)
end

lsmp.on("rlx:playerLoaded", function() photoSoon(8000) end)
lsmp.on("rlx:applySkin", function() if Client.data then photoSoon(4000) end end)
local function photoCommand()
  lsmp.createThread(function()
    local ok, why = Extras.takePhoto()
    Client.notify(ok and L("photo_done") or (L("photo_failed") .. " (" .. tostring(why) .. ")"), ok and "success" or "error")
  end)
end
lsmp.registerCommand("photo", { help = L("help_photo") }, photoCommand)
Commands.registerClient("photo", { help = L("help_photo") }, "rlx")
lsmp.on("rlx:clientCommand:photo", photoCommand)

---------------------------------------------------------------------------
-- Discord presence (the card on the player's Discord profile)
---------------------------------------------------------------------------

local function fill(text)
  local d = Client.data
  if type(text) ~= "string" or not d then return nil end
  local job = d.job or {}
  local vars = {
    name = (d.firstname or "") .. " " .. (d.lastname or ""),
    firstname = d.firstname or "", job = job.label or "", grade = job.grade_label or "",
    players = tostring(#lsmp.getPlayers()),
  }
  return (text:gsub("{(%w+)}", function(k) return vars[k] or "" end)):sub(1, 120)
end

function Extras.presence()
  local cfg = Config.Discord or {}
  if not Modules.on("discord") then return end
  local setDetails, setState = api("discord.setDetails"), api("discord.setState")
  if not setDetails or not Client.data then return end
  pcall(setDetails, fill(cfg.details))
  if setState then pcall(setState, fill(cfg.state)) end
end

lsmp.on("rlx:playerLoaded", Extras.presence)
lsmp.on("rlx:setJob", Extras.presence)
lsmp.on("rlx:dutyChanged", Extras.presence)
lsmp.on("rlx:playerLogout", function()
  local clear = api("discord.clear")
  if clear then pcall(clear) end
end)

---------------------------------------------------------------------------
-- Names above heads (drawn by LS:MP: the account nickname).
-- RP servers often hide them (rlx_hud shows the IDs on demand).
---------------------------------------------------------------------------

function Extras.nametags()
  local cfg = Config.Nametags or {}
  local setStyle = api("nametags.setStyle")
  if not setStyle then return end
  if cfg.mode == "hidden" then
    pcall(setStyle, { visibility = "never" })
  elseif cfg.mode == "near" then
    pcall(setStyle, { distance = cfg.distance or 10, scale = cfg.scale or 0.8 })
  else
    pcall(setStyle, nil)
  end
end
Extras.nametags()

---------------------------------------------------------------------------
-- Pause menu tabs (Config.PauseMenu, recent LS:MP clients)
---------------------------------------------------------------------------

function Extras.pauseMenu()
  local cfg = Config.PauseMenu or {}
  local setVisible, setLabel = api("pauseMenu.setTabVisible"), api("pauseMenu.setTabLabel")
  if setVisible then
    for _, tab in ipairs(cfg.hide or {}) do pcall(setVisible, tab, false) end
  end
  if setLabel then
    for tab, label in pairs(cfg.labels or {}) do
      local text = Util.tr(label)
      if type(text) == "string" and text ~= "" then pcall(setLabel, tab, text) end
    end
  end
end
Extras.pauseMenu()

-- What this LS:MP client offers (F8): RLX uses each one when it is there.
lsmp.createThread(function()
  lsmp.wait(2000)
  local function has(path) return api(path) ~= nil and "yes" or "no" end
  lsmp.log(("[RLX] LS:MP client: key mappings %s, minimap %s, HUD components %s, pause menu %s, decals %s, outlines %s"):format(
    Keys.native and "yes" or "no", has("hud.setMinimapRect"), has("hud.setComponentVisible"), has("pauseMenu.setTabVisible"),
    has("createDecal"), has("outline.showEntity")))
end)

---------------------------------------------------------------------------
-- On-screen cards (ID card, badge, license): RLX.ShowCard(source, card)
---------------------------------------------------------------------------

function Extras.card(card)
  if type(card) ~= "table" then return false end
  if Client.provider("ui") then
    lsmp.emit("rlx:ui:card", card)
  else
    local parts = { tostring(card.title or "") }
    for _, f in ipairs(card.fields or {}) do parts[#parts + 1] = tostring(f.label) .. " : " .. tostring(f.value) end
    Client.notify(table.concat(parts, " · "), "info", 8000)
  end
  return true
end
lsmp.onServer("rlx:card", Extras.card)

---------------------------------------------------------------------------
-- Admin noclip (/noclip: the command is checked on the server)
---------------------------------------------------------------------------

Extras.noclip = false
-- Movement, jump, enter/exit, and all combat (shoot, aim, melee, weapon wheel, reload).
local NOCLIP_KEYS = { 30, 31, 32, 33, 34, 35, 44, 38, 21, 22, 36, 23, 75, 24, 25, 37, 45, 47, 58, 140, 141, 142, 143, 257, 263, 264, 14, 15, 16, 17, 99, 100, 261, 262 }
local NOCLIP_SPEEDS = { 1.0, 3.0, 6.0, 10.0, 16.0, 25.0, 40.0, 70.0, 120.0 }
Extras.noclipSpeed = 4

-- The noclip key bar (letters of the player's keyboard, icons).
local function noclipHints()
  return {
    { keys = { 32, 34, 33, 35 }, label = L("noclip_move") },
    { keys = { 44, 38 }, label = L("noclip_updown") },
    { keys = { "wheel" }, label = L("noclip_speed", NOCLIP_SPEEDS[Extras.noclipSpeed]) },
    { keys = { "shift" }, label = "×4" },
    { keys = { "ctrl" }, label = "÷4" },
  }
end

-- The noclip has its own camera, glued to the entity every frame: GTA's
-- gameplay camera follows with a spring (late when you turn back, as if the
-- character turned around). Without camera natives: the gameplay camera.
local noclipCam = { cam = nil, yaw = 0.0, pitch = 0.0 }
-- Game natives by name, looked up once (missing in a build: nil).
local callCache = {}
local function call(name, ...)
  local f = callCache[name]
  if f == nil then
    local okF, g = pcall(function() return _ENV[name] end)
    f = okF and type(g) == "function" and g or false
    callCache[name] = f
  end
  if not f then return nil end
  local ok, r = pcall(f, ...)
  if ok then return r end
end

local function noclipCamOn(ent)
  local rot = getGameplayCamRot(2)
  noclipCam.yaw, noclipCam.pitch = rot.z, rot.x
  local p = getEntityCoords(ent, true)
  local fov = call("getGameplayCamFov") or 50.0
  local cam = call("createCamWithParams", "DEFAULT_SCRIPTED_CAMERA", p.x, p.y, p.z + 0.6, rot.x, 0.0, rot.z, fov, true, 2)
  if not cam or cam == 0 then noclipCam.cam = nil; return end
  noclipCam.cam = cam
  call("setCamActive", cam, true)
  call("renderScriptCams", true, false, 0, true, true)
end

local function noclipCamOff()
  local cam = noclipCam.cam
  if not cam then return end
  noclipCam.cam = nil
  call("renderScriptCams", false, false, 0, true, true)
  call("destroyCam", cam, false)
  -- The game's camera picks up where the noclip one looked.
  call("setGameplayCamRelativeHeading", 0.0)
  call("setGameplayCamRelativePitch", noclipCam.pitch, 1.0)
end

-- Mouse (or stick) look for the noclip camera: degrees this frame.
local function noclipLook()
  local lx = call("getDisabledControlNormal", 0, 1) or 0.0
  local ly = call("getDisabledControlNormal", 0, 2) or 0.0
  local mouse = call("isUsingKeyboardAndMouse", 0)
  if mouse == nil then mouse = call("isUsingKeyboard", 0) end
  local k = (mouse == false) and (150.0 * getFrameTime()) or 8.0
  noclipCam.yaw = (noclipCam.yaw - lx * k) % 360.0
  noclipCam.pitch = math.max(-89.0, math.min(89.0, noclipCam.pitch - ly * k))
end

local function setNoclip(on)
  local ped = playerPedId()
  local veh = CurrentVehicle(ped)
  local ent = veh ~= 0 and veh or ped
  Extras.noclip = on
  Extras.noclipEntity = on and ent or nil
  -- The position is kept here: reading the game's back every frame rounds
  -- off small steps (slow = delay when starting).
  if on then local p = getEntityCoords(ent, true); Extras.noclipPos = { x = p.x, y = p.y, z = p.z } else Extras.noclipPos = nil end
  -- Weapons put away during noclip.
  if on then pcall(function() setCurrentPedWeapon(ped, getHashKey("WEAPON_UNARMED"), true) end) end
  Client.showKeyHints(on and noclipHints() or nil)
  if on then noclipCamOn(ent) else noclipCamOff() end
  freezeEntityPosition(ent, on)
  setEntityCollision(ent, not on, not on)
  setEntityInvincible(ped, on)
  setEntityVisible(ent, not on, false)
  if ent ~= ped then setEntityVisible(ped, not on, false) end
  Client.notify(on and L("noclip_on") or L("noclip_off"), "info")
end

lsmp.onServer("rlx:noclip", function() setNoclip(not Extras.noclip) end)

lsmp.onTick(function()
  if not Extras.noclip then return end
  local ent = Extras.noclipEntity
  if not ent or not doesEntityExist(ent) then return setNoclip(false) end
  for _, c in ipairs(NOCLIP_KEYS) do disableControlAction(0, c, true) end
  local yaw, pitch
  if noclipCam.cam then
    disableControlAction(0, 1, true); disableControlAction(0, 2, true)
    noclipLook()
    yaw, pitch = noclipCam.yaw, noclipCam.pitch
  else
    local rot = getGameplayCamRot(2)
    yaw, pitch = rot.z, rot.x
  end
  local rz, rx = math.rad(yaw), math.rad(pitch)
  local fx, fy, fz = -math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx)
  local rxv, ryv = math.cos(rz), math.sin(rz)
  -- Wheel: faster or slower; Shift: x4; Ctrl: /4.
  local step = 0
  if isDisabledControlJustPressed(0, 15) or isDisabledControlJustPressed(0, 261) then step = 1 end
  if isDisabledControlJustPressed(0, 14) or isDisabledControlJustPressed(0, 262) then step = -1 end
  if step ~= 0 then
    Extras.noclipSpeed = math.max(1, math.min(#NOCLIP_SPEEDS, Extras.noclipSpeed + step))
    Client.showKeyHints(noclipHints())
  end
  local base = NOCLIP_SPEEDS[Extras.noclipSpeed]
  local mult = isDisabledControlPressed(0, 21) and 4.0 or (isDisabledControlPressed(0, 36) and 0.25 or 1.0)
  local speed = base * mult * getFrameTime()
  local p = Extras.noclipPos
  if not p then local c = getEntityCoords(ent, true); p = { x = c.x, y = c.y, z = c.z }; Extras.noclipPos = p end
  local x, y, z = p.x, p.y, p.z
  if isDisabledControlPressed(0, 32) then x, y, z = x + fx * speed, y + fy * speed, z + fz * speed end
  if isDisabledControlPressed(0, 33) then x, y, z = x - fx * speed, y - fy * speed, z - fz * speed end
  if isDisabledControlPressed(0, 34) then x, y = x - rxv * speed, y - ryv * speed end
  if isDisabledControlPressed(0, 35) then x, y = x + rxv * speed, y + ryv * speed end
  if isDisabledControlPressed(0, 44) then z = z + speed end
  if isDisabledControlPressed(0, 38) then z = z - speed end
  p.x, p.y, p.z = x, y, z
  -- Without "warp": otherwise the game clears the traffic and the pedestrians you go through.
  setEntityCoordsNoOffset(ent, x, y, z, false, false, false)
  setEntityHeading(ent, yaw)
  if noclipCam.cam then
    call("setCamCoord", noclipCam.cam, x, y, z + 0.6)
    call("setCamRot", noclipCam.cam, pitch, 0.0, yaw, 2)
  end
end)

-- rlx stops (reload) during a noclip: give the game camera back.
lsmp.on("resourceStop", function(name) if name == "rlx" then noclipCamOff() end end)

---------------------------------------------------------------------------
-- Targeting options (server/targets.lua): the list, kept here, and the sorting
-- for an aimed entity. rlx_target (or your resource) does the display.
---------------------------------------------------------------------------

Extras.targets = { version = -1, list = {} }

function Extras.loadTargets()
  local res = lsmp.callServer("rlx:targets")
  if res and res.ok and type(res.data) == "table" then Extras.targets = res.data end
end
lsmp.on("rlx:playerLoaded", function() lsmp.createThread(Extras.loadTargets) end)
lsmp.onServer("rlx:targetsChanged", function(version)
  if version ~= Extras.targets.version and Client.data then lsmp.createThread(Extras.loadTargets) end
end)

local function hasAccess(map, name, grade)
  return map and map[name] ~= nil and (grade or 0) >= map[name]
end

-- The game gives signed or unsigned models depending on the functions: always
-- compare on unsigned 32 bits.
local function u32(h) h = math.tointeger(h); return h and (h & 0xFFFFFFFF) or nil end

-- Why an option does not fit what is aimed at (nil: it fits).
local function reject(t, info, d)
  local job, gang = d.job or {}, d.gang or {}
  if t.type == "zone" then
    if not (t.coords and info.coords) then return "no position" end
    if Util.distance(info.coords, t.coords) > t.radius then return "outside the zone" end
    if (info.distance or 0) > t.distance + t.radius then return "too far" end
  else
    if t.type ~= info.type then return "type " .. tostring(t.type) end
    if (info.distance or 0) > t.distance then return ("too far (%.1f > %.1f m)"):format(info.distance or 0, t.distance) end
  end
  if t.models then
    local m, found = u32(info.model), false
    for _, h in ipairs(t.models) do if u32(h) == m then found = true; break end end
    if not found then return "other model" end
  end
  if t.owned and not info.plate then return "vehicle without an RLX plate" end
  if t.meta then
    if not info.netId then return "not a networked entity" end
    local okM, v = pcall(lsmp.getEntityMeta, info.netId, t.meta.key)
    if not okM or v == nil or v == lsmp.null or (t.meta.value ~= nil and v ~= t.meta.value) then return "not this one (" .. tostring(t.meta.key) .. ")" end
  end
  if t.job or t.gang then
    local okJob = hasAccess(t.job, job.name, job.grade)
    if okJob and t.onDuty and job.hasDuty and not job.onDuty then okJob = false end
    if not okJob and not hasAccess(t.gang, gang.name, gang.grade) then return "job / gang" end
  end
  if t.item then
    local n = 0
    for _, it in ipairs(d.inventory or {}) do if it.name == t.item then n = n + it.count end end
    if n < 1 then return "item required: " .. t.item end
  end
  return nil
end

-- info = { type = "vehicle"|"ped"|"player"|"object"|"zone", model, distance, plate?, coords? } :
-- the options the player can choose, in order.
local debugInfo = nil
function Extras.targetOptions(info)
  local d = Client.data
  if not d or type(info) ~= "table" then return {} end
  local out = {}
  for _, t in ipairs(Extras.targets.list or {}) do
    if not reject(t, info, d) then
      out[#out + 1] = { key = t.key, label = t.label, description = t.description, icon = t.icon }
    end
  end
  return out
end

-- Diagnostics (/targetdebug of rlx_target): the known targets, and why
-- each one is left out for what is aimed at.
function Extras.setTargetDebug(info) debugInfo = type(info) == "table" and info or nil end
function Extras.targetDebug()
  local out = { count = #(Extras.targets.list or {}), version = Extras.targets.version, reasons = {} }
  if debugInfo and Client.data then
    for _, t in ipairs(Extras.targets.list or {}) do
      local why = reject(t, debugInfo, Client.data)
      out.reasons[#out.reasons + 1] = t.label .. " : " .. (why or "OK")
      if #out.reasons >= 8 then break end
    end
  end
  return out
end
