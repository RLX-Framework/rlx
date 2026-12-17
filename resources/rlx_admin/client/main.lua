-- RLX Admin (client): the staff window (F9 or /admin), names and IDs over
-- heads, every player on the map. The view of a player's game is the core's
-- RLX.CapturePlayerView. The server checks every permission again.

if lsmp.gameType() ~= "MP" then return end

local T = RLX.Translator(Locales)
local C = AdminConfig
local PAGE_URL = "rsc://rlx_admin/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 60 }), PAGE_URL)
local open = false
local names, blips, devinfo = false, false, false
local roster = {} -- [id] = character name, for the names over heads

page:on("load", function()
  page:emit("init", { texts = Locales[RLX.GetLocale() or "en"] or Locales.en, lang = RLX.GetLocale() or "en" })
end)
page:on("log", function(text) lsmp.log("[rlx_admin page] " .. tostring(text)) end)

local function remember(players)
  roster = {}
  for _, p in ipairs(players or {}) do roster[p.id] = p.name or p.account end
end

local function rpc(name, args)
  local r = lsmp.callServer("rlx_admin:rpc", name, args)
  return type(r) == "table" and r or { ok = false }
end

local function hide()
  if not open then return end
  open = false
  page:emit("close")
  page:setFocus(false)
end

local function show()
  if open or not RLX.IsPlayerLoaded() then return end
  local res = rpc("open")
  if not res.ok then return RLX.ShowNotification(res.msg or T("denied"), "error") end
  open = true
  remember(res.players)
  res.names, res.blips, res.devinfo = names, blips, devinfo
  page:emit("open", res)
  page:setFocus(true)
end

page:on("close", hide)
page:on("focusLost", hide)

-- Every call of the page goes to the server (rlx_admin:rpc), which checks it.
page:on("rpc", function(name, args)
  local r = rpc(name, args)
  if name == "players" and r.ok then remember(r.players) end
  if name == "action" and type(args) == "table" then
    local action = args.action
    if r.msg then RLX.ShowNotification(r.msg, r.ok and "success" or "error") end
    if r.ok and type(r.extra) == "table" then
      if r.extra.toggle == "names" then names = not names end
      if r.extra.toggle == "blips" then blips = not blips end
      if r.extra.toggle == "devinfo" then devinfo = not devinfo end
    end
    -- Moving away: the window closes (teleports, noclip, a car).
    if r.ok and (action == "goto" or action == "tpm" or action == "tp" or action == "noclip" or action == "car" or action == "spectate" or action == "spawnprop") then hide() end
  end
  r.names, r.blips, r.devinfo = names, blips, devinfo
  return r
end)

page:on("coords", function()
  local ped = playerPedId()
  local p = getEntityCoords(ped, true)
  return { x = math.floor(p.x * 100) / 100, y = math.floor(p.y * 100) / 100, z = math.floor(p.z * 100) / 100, heading = math.floor(getEntityHeading(ped) * 10) / 10 }
end)

lsmp.onServer("rlx_admin:reports", function(list) if open then page:emit("reports", list) end end)

-- Only the staff (permission rlx.admin) gets this key, and sees it in the game settings.
RLX.RegisterKeyAction("admin", T("key_admin"), "F9", "Staff", { permission = "rlx.admin" })
RLX.OnKey("admin", function()
  if open then return end
  lsmp.createThread(show)
end)
RLX.RegisterCommand("admin", { help = T("admin_help") }, function() lsmp.createThread(show) end)

lsmp.on("rlx:playerLogout", function() hide(); names = false; blips = false; devinfo = false end)

---------------------------------------------------------------------------
-- Every player on the map (self tool "blips"): positions from the server
-- every 2 s, one blip per player with its heading.
---------------------------------------------------------------------------

local playerBlips, freeBlips = {}, {}

local function hideAll()
  for id, h in pairs(playerBlips) do setBlipDisplay(h, 0); freeBlips[#freeBlips + 1] = h; playerBlips[id] = nil end
end

lsmp.createThread(function()
  while true do
    lsmp.wait(2000)
    if blips or names then
      local r = lsmp.callServer("rlx_admin:positions")
      local seen = {}
      for _, p in ipairs(type(r) == "table" and r or {}) do
        roster[p.id] = p.name or roster[p.id]
      end
      for _, p in ipairs(blips and type(r) == "table" and r or {}) do
        seen[p.id] = true
        local h = playerBlips[p.id]
        if not h then
          h = table.remove(freeBlips)
          if h then setBlipDisplay(h, 4); setBlipCoords(h, p.x, p.y, p.z) else h = addBlipForCoord(p.x, p.y, p.z) end
          setBlipSprite(h, 1)
          setBlipColour(h, p.dead and 1 or 0)
          setBlipScale(h, 0.85)
          setBlipAsShortRange(h, false)
          pcall(showHeadingIndicatorOnBlip, h, true)
          beginTextCommandSetBlipName("STRING")
          addTextComponentSubstringPlayerName(("[%d] %s"):format(p.id, p.name or ""))
          endTextCommandSetBlipName(h)
          playerBlips[p.id] = h
        else
          setBlipCoords(h, p.x, p.y, p.z)
          setBlipColour(h, p.dead and 1 or 0)
        end
        pcall(setBlipRotation, h, math.floor(p.heading or 0))
      end
      for id, h in pairs(playerBlips) do
        if not seen[id] then setBlipDisplay(h, 0); freeBlips[#freeBlips + 1] = h; playerBlips[id] = nil end
      end
    end
    if not blips and next(playerBlips) then hideAll() end
  end
end)

---------------------------------------------------------------------------
-- Names and IDs over heads (self tool "names"); no shooting while the window
-- is open.
---------------------------------------------------------------------------

lsmp.onTick(function()
  if open then
    disableControlAction(0, 24, true)
    disableControlAction(0, 25, true)
  end
  if not names then return end
  local me = getEntityCoords(playerPedId(), true)
  local max = C.namesDistance or 150.0
  for _, id in ipairs(lsmp.getPlayers()) do
    local ped = lsmp.getPlayerPed(id)
    if ped and ped ~= 0 then
      local p = getEntityCoords(ped, true)
      local d = math.sqrt((p.x - me.x) ^ 2 + (p.y - me.y) ^ 2 + (p.z - me.z) ^ 2)
      if d <= max then
        local ok, s = pcall(lsmp.worldToScreen, { x = p.x, y = p.y, z = p.z + 1.05 })
        if ok and s and s.onScreen then
          setTextFont(4)
          setTextScale(0.0, d < 25 and 0.38 or 0.3)
          setTextColour(255, 255, 255, 225)
          setTextCentre(true)
          setTextOutline()
          beginTextCommandDisplayText("STRING")
          addTextComponentSubstringPlayerName(("[%d] %s"):format(id, roster[id] or ""))
          endTextCommandDisplayText(s.x, s.y)
        end
      end
    end
  end
end)

---------------------------------------------------------------------------
-- Dev tab: live coordinates and the aimed entity, drawn on screen; the
-- area cleared here too (traffic only this game knows); objects placed.
---------------------------------------------------------------------------

-- Game natives by name, looked up once (missing in a build: false).
local nativeLookup = {}
local function nat(name, ...)
  local okF, f = true, nativeLookup[name]
  if f == nil then
    local okL, g = pcall(function() return _ENV[name] end)
    f = okL and type(g) == "function" and g or false
    nativeLookup[name] = f
  end
  if not okF or type(f) ~= "function" then return nil end
  local ok, a, b = pcall(f, ...)
  if ok then return a, b end
end

local function line(text, x, y, scale, r, g, b)
  setTextFont(4)
  setTextScale(0.0, scale or 0.36)
  setTextColour(r or 255, g or 255, b or 255, 235)
  setTextOutline()
  beginTextCommandDisplayText("STRING")
  addTextComponentSubstringPlayerName(text)
  endTextCommandDisplayText(x, y)
end

local TYPES = { [1] = "ped", [2] = "vehicle", [3] = "object" }
local aimed = nil
lsmp.createThread(function()
  while true do
    lsmp.wait(devinfo and 150 or 1000)
    if devinfo then
      local hit = RLX.RaycastCamera(60.0)
      aimed = (type(hit) == "table" and hit.hit) and hit or nil
    else
      aimed = nil
    end
  end
end)

lsmp.onTick(function()
  if not devinfo then return end
  local ped = playerPedId()
  local p = getEntityCoords(ped, true)
  local h = getEntityHeading(ped)
  local s1 = nat("getStreetNameAtCoord", p.x, p.y, p.z)
  local street = s1 and nat("getStreetNameFromHashKey", s1) or ""
  local zone = nat("getNameOfZone", p.x, p.y, p.z) or ""
  local interior = nat("getInteriorFromEntity", ped) or 0
  line(("x %.2f   y %.2f   z %.2f   h %.1f"):format(p.x, p.y, p.z, h), 0.5 - 0.11, 0.012, 0.42)
  line(("%s  ·  %s%s"):format(street, zone, interior ~= 0 and ("  ·  interior " .. interior) or ""), 0.5 - 0.11, 0.04, 0.34, 190, 200, 215)
  local a = aimed
  if not a then return end
  local hp = a.position
  if hp then
    drawMarker(28, hp.x, hp.y, hp.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.08, 0.08, 0.08, 61, 139, 255, 200, false, false, 2, false)
  end
  local rows = {}
  rows[#rows + 1] = ("hit  %.2f, %.2f, %.2f"):format(hp.x, hp.y, hp.z)
  if a.normal then rows[#rows + 1] = ("normal  %.2f, %.2f, %.2f"):format(a.normal.x, a.normal.y, a.normal.z) end
  if a.entity then
    rows[#rows + 1] = ("%s  ·  netId %s"):format(tostring(a.type or "?"), tostring(a.netId or "local"))
    if a.model then rows[#rows + 1] = ("model %s (0x%08X)"):format(tostring(a.model), (tonumber(a.model) or 0) & 0xFFFFFFFF) end
    local e = getEntityCoords(a.entity, true)
    rows[#rows + 1] = ("pos %.2f, %.2f, %.2f  h %.1f"):format(e.x, e.y, e.z, getEntityHeading(a.entity))
    rows[#rows + 1] = ("health %s"):format(tostring(nat("getEntityHealth", a.entity) or "?"))
    if a.type == "vehicle" then
      rows[#rows + 1] = ("plate %s  ·  speed %.0f km/h"):format(tostring(nat("getVehicleNumberPlateText", a.entity) or "?"), (nat("getEntitySpeed", a.entity) or 0) * 3.6)
    end
    if a.netId then
      for _, k in ipairs({ "rlx:plate", "rlx:prop", "rlx:ped", "rlx:fuel", "rlx:locked" }) do
        local ok, v = pcall(lsmp.getEntityMeta, a.netId, k)
        if ok and v ~= nil then rows[#rows + 1] = k .. " = " .. tostring(type(v) == "table" and "{...}" or v) end
      end
    end
  end
  for i, r in ipairs(rows) do line(r, 0.52, 0.42 + (i - 1) * 0.024, 0.32, 230, 236, 245) end
end)

-- The area, on this game's side too (local traffic, objects).
lsmp.onServer("rlx_admin:clearArea", function(radius)
  local p = getEntityCoords(playerPedId(), true)
  local r = (tonumber(radius) or 50) + 0.0
  nat("clearAreaOfVehicles", p.x, p.y, p.z, r, false, false, false, false, false)
  nat("clearAreaOfPeds", p.x, p.y, p.z, r, 1)
  nat("clearAreaOfObjects", p.x, p.y, p.z, r, 0)
end)

-- Dev tab > Place an object: the ghost, then the server makes it.
lsmp.onServer("rlx_admin:placeProp", function(model)
  if type(model) ~= "string" or RLX.IsPlacing() then return end
  lsmp.createThread(function()
    local spot = RLX.PlaceObject(model, { maxDistance = 15 })
    if spot then RLX.TriggerServerEvent("rlx_admin:propPlaced", model, spot) end
  end)
end)