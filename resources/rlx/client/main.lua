-- RLX (client): player data, screen providers, small actions
-- asked by the server (teleport, healing, vehicles).
--
-- The core has no web page. Screens are separate resources that
-- announce themselves as "providers" (RLX.RegisterProvider):
--   "characters" (rlx_identity), "ui" and "notify" (rlx_ui), "inventory"
--   (rlx_inventory), "hud" (rlx_hud), "death" (rlx_death), "skin" (rlx_skin).
-- Without a provider, the core copes (automatic character choice,
-- game notifications, automatic respawn, default look).
--
-- Local events emitted here, to listen to from any client resource
-- with lsmp.on:
--   rlx:playerLoaded (playerData)     rlx:playerLogout ()
--   rlx:setAccountMoney (account)     rlx:setJob (job, oldJob)
--   rlx:setGang (gang, oldGang)       rlx:inventoryChanged (items, weight, maxWeight)
--   rlx:setMeta (key, value)          rlx:notify (text, kind, durationMs)
--   rlx:sharedChanged (shared)        rlx:ui:textui (text | nil)

if lsmp.gameType() ~= "MP" then return end

-- The vehicle the ped sits in (0 otherwise). Under LS:MP, getVehiclePedIsIn(ped, false)
-- also returns the last vehicle, even on foot: check first.
function CurrentVehicle(ped)
  ped = ped or playerPedId()
  if not isPedInAnyVehicle(ped, false) then return 0 end
  return getVehiclePedIsIn(ped, false)
end

-- The framework spawns the player itself (after the character choice).
lsmp.setAutoSpawn(false)

Client = {
  me = lsmp.getLocalPlayer(),
  data = nil,       -- PlayerData of the character in game
  shared = nil,     -- jobs, gangs, items, accounts, statuses, licenses
  providers = {},   -- [kind] = resource
}

function Client.loaded() return Client.data ~= nil end

---------------------------------------------------------------------------
-- Screen providers
---------------------------------------------------------------------------

local KINDS = { characters = true, ui = true, notify = true, inventory = true, hud = true, death = true, skin = true }

function Client.registerProvider(kind, resource)
  if not KINDS[kind] then return false, "unknown kind: " .. tostring(kind) end
  Client.providers[kind] = resource
  lsmp.emit("rlx:providerRegistered", kind, resource)
  return true
end

function Client.provider(kind)
  local res = Client.providers[kind]
  if res and lsmp.getResourceState(res) ~= "started" then
    Client.providers[kind] = nil
    return nil
  end
  return res
end

-- A facade resource stops: take over again.
lsmp.on("resourceStop", function(name)
  for kind, res in pairs(Client.providers) do
    if res == name then Client.providers[kind] = nil end
  end
end)

---------------------------------------------------------------------------
-- Notifications and on-screen help
---------------------------------------------------------------------------

-- Without a notification resource: the game's ones (above the minimap).
local function nativeNotify(text)
  beginTextCommandThefeedPost("STRING")
  addTextComponentSubstringPlayerName(text)
  endTextCommandThefeedPostTicker(false, true)
end

-- text: a text, or { title, text, kind, duration, icon } (a title and an icon
-- above the text). The "notify" resource gets (text, kind, ms, extra).
function Client.notify(text, kind, durationMs)
  local extra = nil
  if type(text) == "table" then
    extra = { title = text.title, icon = text.icon }
    kind = text.kind or kind
    durationMs = text.duration or durationMs
    text = text.text
  end
  text = tostring(text or "")
  kind = kind or "info"
  lsmp.emit("rlx:notify", text, kind, durationMs, extra)
  if not Client.provider("notify") then pcall(nativeNotify, extra and extra.title and (extra.title .. "~n~" .. text) or text) end
end

lsmp.onServer("rlx:notify", function(text, kind, ms) Client.notify(text, kind, ms) end)

-- Command replies: also in the chat, if there is one.
lsmp.onServer("rlx:chatSystem", function(text) lsmp.emit("chat:system", text) end)

-- On-screen help ("[E] Open"): shown by the "ui" resource.
-- Config.TextUI = "game" : GTA's own help box (top left), the key drawn by the
-- game from the player's keyboard ("[E] Garage" becomes "~INPUT_PICKUP~ Garage").
-- "ui" : the rlx_ui page.
Client.textui = nil
local gameHelp = nil
function Client.showTextUI(text, control)
  Client.textui = text and tostring(text) or nil
  gameHelp = nil
  if Client.textui and Config.TextUI ~= "ui" then
    local token = control and Keys.token(control)
    local t = Client.textui
    if token then t = token .. " " .. t:gsub("^%[[^%]]*%]%s*", "") end
    gameHelp = t:sub(1, 99)
    lsmp.emit("rlx:ui:textui", nil)
    return true
  end
  lsmp.emit("rlx:ui:textui", Client.textui)
  return true
end

lsmp.onTick(function()
  local text = gameHelp
  if not text then return end
  pcall(function()
    beginTextCommandDisplayHelp("STRING")
    addTextComponentSubstringPlayerName(text)
    endTextCommandDisplayHelp(0, false, false, -1)
  end)
end)

-- Key bar (noclip, camera, mini-games...), drawn by GTA itself
-- (its "instructional buttons", bottom right): the key icons
-- are the game's, on the player's keyboard layout.
--   Client.showKeyHints({ { keys = { 32, 34, 33, 35 }, label = "Move" },
--                         { keys = { "wheel" }, label = "Vitesse : 6" } })
-- A key: a game control, an RLX action ("action:lock"), or a name:
-- "wheel", "mouse", "lmb", "rmb", "shift", "ctrl", "alt", "space", "enter",
-- "esc", "tab". nil: hidden. If the game cannot draw it, the rlx_ui
-- page takes over (local event "rlx:ui:keyhints").
local function nativeFn(name)
  local ok, f = pcall(function() return _ENV[name] end)
  return ok and type(f) == "function" and f or nil
end
local NAMED_CONTROLS = { wheel = 241, mouse = 1, lmb = 24, rmb = 25, shift = 21, ctrl = 36, alt = 19, space = 22, enter = 191, esc = 200, tab = 37 }
local ICON_CONTROLS = { [21] = "shift", [36] = "ctrl", [19] = "alt", [22] = "space", [191] = "enter", [200] = "esc", [37] = "tab",
  [24] = "lmb", [25] = "rmb", [14] = "wheel", [15] = "wheel", [241] = "wheel", [242] = "wheel", [1] = "mouse" }

local function controlOf(k)
  if type(k) == "string" then
    local action = k:match("^action:(.+)$")
    if action then return Keys.control(action) end
    return NAMED_CONTROLS[k]
  end
  return math.tointeger(k)
end

-- What the game draws for a control ("t_W", "b_1015"...), depending on the native's name.
local buttonNative = nativeFn("getControlInstructionalButtonsString") or nativeFn("getControlInstructionalButton")
function Client.buttonString(control)
  if not buttonNative or not control then return nil end
  for _, pad in ipairs({ 2, 0 }) do
    local ok, s = pcall(buttonNative, pad, control, true)
    if ok and type(s) == "string" and s ~= "" then return s end
  end
  return nil
end

-- Fallback (rlx_ui page): a letter or an icon.
local function keyGlyph(control)
  if ICON_CONTROLS[control] then return { icon = ICON_CONTROLS[control] } end
  local s = Client.buttonString(control)
  if s and s:sub(1, 2) == "t_" then return { text = s:sub(3) } end
  for _, kb in ipairs(Keys.KEYBOARD) do if kb.control == control then return { text = kb.label } end end
  return { text = "?" }
end

local SF = {}
for _, n in ipairs({ "requestScaleformMovie", "hasScaleformMovieLoaded", "beginScaleformMovieMethod", "endScaleformMovieMethod",
  "scaleformMovieMethodAddParamInt", "scaleformMovieMethodAddParamPlayerNameString", "beginTextCommandScaleformString",
  "endTextCommandScaleformString", "addTextComponentSubstringPlayerName", "drawScaleformMovieFullscreen" }) do SF[n] = nativeFn(n) end
local function scaleformReady() for _, f in pairs(SF) do if not f then return false end end return true end

local gtaBar, barSerial = nil, 0
local function method(movie, name, ...)
  SF.beginScaleformMovieMethod(movie, name)
  for _, v in ipairs({ ... }) do SF.scaleformMovieMethodAddParamInt(v) end
  SF.endScaleformMovieMethod()
end

-- Builds GTA's bar; false if the game cannot (fallback to the page).
local function buildGtaBar(rows, serial)
  if not scaleformReady() then return false end
  local movie = SF.requestScaleformMovie("instructional_buttons")
  local t = 0
  while not SF.hasScaleformMovieLoaded(movie) and t < 3000 do lsmp.wait(10); t = t + 10 end
  if not SF.hasScaleformMovieLoaded(movie) or serial ~= barSerial then return serial ~= barSerial end
  method(movie, "CLEAR_ALL")
  method(movie, "SET_CLEAR_SPACE", 200)
  -- GTA orders its slots from right to left: reversed to read in order.
  for i = #rows, 1, -1 do
    local r = rows[i]
    SF.beginScaleformMovieMethod(movie, "SET_DATA_SLOT")
    SF.scaleformMovieMethodAddParamInt(#rows - i)
    for b = #r.buttons, 1, -1 do SF.scaleformMovieMethodAddParamPlayerNameString(r.buttons[b]) end
    SF.beginTextCommandScaleformString("STRING")
    SF.addTextComponentSubstringPlayerName(r.label)
    SF.endTextCommandScaleformString()
    SF.endScaleformMovieMethod()
  end
  method(movie, "SET_BACKGROUND_COLOUR", 0, 0, 0, 80)
  method(movie, "DRAW_INSTRUCTIONAL_BUTTONS")
  gtaBar = movie
  return true
end

Client.keyHints = nil
function Client.showKeyHints(list)
  barSerial = barSerial + 1
  local serial = barSerial
  gtaBar = nil
  if type(list) ~= "table" then
    Client.keyHints = nil
    lsmp.emit("rlx:ui:keyhints", nil)
    return true
  end
  local rows, page, complete = {}, {}, true
  for _, h in ipairs(list) do
    if type(h) == "table" then
      local buttons, glyphs = {}, {}
      for _, k in ipairs(type(h.keys) == "table" and h.keys or { h.key }) do
        local control = controlOf(k)
        if control then
          local s = Client.buttonString(control)
          if s then buttons[#buttons + 1] = s else complete = false end
          glyphs[#glyphs + 1] = keyGlyph(control)
        end
      end
      local label = tostring(h.label or ""):sub(1, 48)
      rows[#rows + 1] = { buttons = buttons, label = label }
      page[#page + 1] = { keys = glyphs, label = label }
    end
    if #rows >= 10 then break end
  end
  Client.keyHints = page
  lsmp.createThread(function()
    local ok = complete and buildGtaBar(rows, serial)
    if serial ~= barSerial then return end
    -- The game draws the bar: the page shows nothing. Otherwise, the page.
    lsmp.emit("rlx:ui:keyhints", (not ok) and page or nil)
  end)
  return true
end

lsmp.onTick(function()
  if gtaBar then pcall(SF.drawScaleformMovieFullscreen, gtaBar, 255, 255, 255, 255, 0) end
end)

-- LS:MP clock (/time): LS:MP resyncs the time every second without setting
-- the speed of the game clock (sky flickering when paused, clouds
-- going back in real time). The game is set too, if LS:MP allows it.
local function smoothClock(paused, ms)
  local pause = nativeFn("pauseClock")
  local rate = nativeFn("networkOverrideClockMillisecondsPerGameMinute")
  if pause then pcall(pause, paused == true) end
  if rate and math.tointeger(ms) then pcall(rate, math.tointeger(ms)) end
end
lsmp.on("clockChange", function(_, _, _, paused, ms) smoothClock(paused, ms) end)
lsmp.createThread(function()
  local get = Util.api("clock", "get")
  local c = get and get()
  if c then smoothClock(c.paused, c.msPerGameMinute) end
end)

---------------------------------------------------------------------------
-- Updates sent by the server
---------------------------------------------------------------------------

lsmp.onServer("rlx:sync", function(kind, value, extra)
  local d = Client.data
  if not d then return end
  if kind == "account" then
    local found = false
    for i, a in ipairs(d.accounts) do
      if a.name == value.name then d.accounts[i] = value; found = true end
    end
    if not found then d.accounts[#d.accounts + 1] = value end
    lsmp.emit("rlx:setAccountMoney", value)
  elseif kind == "job" then
    d.job = value
    lsmp.emit("rlx:setJob", value, extra)
  elseif kind == "gang" then
    d.gang = value
    lsmp.emit("rlx:setGang", value, extra)
  elseif kind == "inventory" then
    d.inventory, d.weight, d.maxWeight = value.items, value.weight, value.maxWeight
    lsmp.emit("rlx:inventoryChanged", d.inventory, d.weight, d.maxWeight)
  elseif kind == "maxWeight" then
    d.maxWeight = value
    lsmp.emit("rlx:inventoryChanged", d.inventory, d.weight, d.maxWeight)
  elseif kind == "meta" then
    d.metadata[value.key] = value.value
    lsmp.emit("rlx:setMeta", value.key, value.value)
  elseif kind == "name" then
    d.firstname, d.lastname = value.firstname, value.lastname
    lsmp.emit("rlx:setName", value.firstname, value.lastname)
  end
end)

lsmp.onServer("rlx:shared", function(shared)
  Client.shared = shared
  lsmp.emit("rlx:sharedChanged", shared)
end)

---------------------------------------------------------------------------
-- Actions asked by the server
---------------------------------------------------------------------------

-- Ground under a point (the world loads around it first).
local function groundAt(x, y, startZ)
  for _ = 1, 20 do
    requestCollisionAtCoord(x, y, startZ)
    local found, z = getGroundZFor3dCoord(x, y, startZ, false, 0)
    if found then return z end
    lsmp.wait(50)
  end
  for h = 1000, 0, -50 do
    requestCollisionAtCoord(x, y, h)
    lsmp.wait(0)
    local found, z = getGroundZFor3dCoord(x, y, h + 0.0, false, 0)
    if found then return z end
  end
  return nil
end

function Client.teleport(x, y, z, heading, findGround)
  if not x or not y or not z then return false end
  lsmp.createThread(function()
    local ped = playerPedId()
    local veh = CurrentVehicle(ped)
    local ent = (veh ~= 0 and getPedInVehicleSeat(veh, -1, false) == ped) and veh or ped
    doScreenFadeOut(250)
    lsmp.wait(260)
    freezeEntityPosition(ent, true)
    setEntityCoords(ent, x, y, z, false, false, false, false)
    if findGround then
      local gz = groundAt(x, y, z)
      if gz then setEntityCoords(ent, x, y, gz + 0.1, false, false, false, false) end
    else
      local t = 0
      while not hasCollisionLoadedAroundEntity(ent) and t < 3000 do
        requestCollisionAtCoord(x, y, z)
        lsmp.wait(50)
        t = t + 50
      end
    end
    if heading then setEntityHeading(ent, heading) end
    freezeEntityPosition(ent, false)
    doScreenFadeIn(250)
  end)
  return true
end

lsmp.onServer("rlx:teleport", function(x, y, z, heading, findGround)
  Client.teleport(x, y, z, heading, findGround == true)
end)

lsmp.onServer("rlx:tpm", function()
  local blip = getFirstBlipInfoId(8)
  if not blip or blip == 0 or not doesBlipExist(blip) then
    Client.notify(L("no_waypoint"), "error")
    return
  end
  local c = getBlipInfoIdCoord(blip)
  Client.teleport(c.x, c.y, 500.0, nil, true)
end)

lsmp.onServer("rlx:heal", function()
  local ped = playerPedId()
  setEntityHealth(ped, getEntityMaxHealth(ped), 0)
  clearPedBloodDamage(ped)
  Client.notify(L("healed"), "success")
end)

lsmp.onServer("rlx:kill", function()
  setEntityHealth(playerPedId(), 0, 0)
end)

lsmp.onServer("rlx:coords", function()
  local ped = playerPedId()
  local c = getEntityCoords(ped, true)
  local text = ("%.2f, %.2f, %.2f, cap %.1f"):format(c.x, c.y, c.z, getEntityHeading(ped))
  lsmp.log(text)
  Client.notify(text, "info", 10000)
end)

-- The server prepares /car: a valid model, and a spot in front of the player.
lsmp.onCall("rlx:vehicleSpot", function(model)
  local hash = getHashKey(tostring(model))
  if not isModelInCdimage(hash) or not isModelAVehicle(hash) then return { error = L("unknown_model") } end
  local ped = playerPedId()
  local c = getEntityCoords(ped, true)
  local f = getEntityForwardVector(ped)
  return { x = c.x + f.x * 3.0, y = c.y + f.y * 3.0, z = c.z + 0.5, heading = getEntityHeading(ped) }
end)

lsmp.onServer("rlx:enterVehicle", function(netId)
  lsmp.createThread(function()
    for _ = 1, 100 do
      local veh = lsmp.getEntityFromNetId(netId)
      if veh and veh ~= 0 then
        setPedIntoVehicle(playerPedId(), veh, -1)
        return
      end
      lsmp.wait(50)
    end
  end)
end)

---------------------------------------------------------------------------
-- Position sent regularly (saving)
---------------------------------------------------------------------------

lsmp.createThread(function()
  while true do
    lsmp.wait(math.max(5, Config.PositionReportSeconds) * 1000)
    if Client.data and not Client.dead then
      local ped = playerPedId()
      local c = getEntityCoords(ped, true)
      lsmp.emitServer("rlx:position", c.x, c.y, c.z, getEntityHeading(ped))
    end
  end
end)
