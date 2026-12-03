-- RLX (client): interaction points, markers and blips (points module).
--
-- Two kinds of points:
--   * the server's ones (server-side RLX.AddPoint): received from rlx, a press
--     goes back to the server, which checks and tells the owning resource;
--   * a client resource's ones (client-side RLX.AddPoint): the action is
--     sent to that resource ("rlx:point:<resource>:<id>").
-- Fields: coords, radius, distance, text (help "[E] ..."), label3d (text
-- above the point), key, marker = { type, size, color, bob, rotate,
-- offsetZ }, job (text or list), onDuty, minGrade, dimension, events
-- (true: also "enter" / "exit"), onFoot (true: on foot only, not in a vehicle).
--
-- A removed blip is deleted with removeBlip. A build where that has no
-- effect (LS:MP before 0.7.2) gets the old way: the blip is hidden, and
-- reused by the next one.

if lsmp.gameType() ~= "MP" then return end

Points = { list = {}, near = {}, inside = nil, blips = {}, freeBlips = {}, nextId = 0 }

local function enabled() return Modules.on("points") end

local function allowed(p)
  if p.dimension and lsmp.getPlayerDimension(Client.me) ~= p.dimension then return false end
  if not p.jobs then return true end
  local d = Client.data
  if not d then return false end
  for _, j in ipairs(p.jobs) do
    if d.job.name == j then
      if p.onDuty and not d.job.onDuty then return false end
      if p.minGrade and d.job.grade < p.minGrade then return false end
      return true
    end
    if d.gang and d.gang.name == j then return true end
  end
  return false
end

-- A point (shape checked as on the server).
function Points.set(p)
  if type(p) ~= "table" or not p.id or not Util.isVec(p.coords) then return end
  p.coords = Util.vec(p.coords)
  p.radius = p.radius or 1.5
  p.distance = p.distance or Config.Points.drawDistance
  p.key = p.key or Config.Points.key
  Points.list[p.id] = p
end

function Points.remove(id)
  local p = Points.list[id]
  if not p then return false end
  if Points.inside == p then
    Points.inside = nil
    UIK.hideTextUI()
  end
  Points.list[id] = nil
  return true
end

local function clientDef(def, owner)
  if type(def) ~= "table" or type(def.coords) ~= "table" then return nil, "coords expected" end
  local x, y, z = Util.toNumber(def.coords.x), Util.toNumber(def.coords.y), Util.toNumber(def.coords.z)
  if not x or not y or not z then return nil, "invalid coords" end
  Points.nextId = Points.nextId + 1
  local jobs
  if type(def.job) == "string" then jobs = { def.job } elseif type(def.job) == "table" then jobs = def.job end
  local m = def.marker
  return {
    id = "c:" .. owner .. ":" .. tostring(def.id or Points.nextId), localId = tostring(def.id or Points.nextId),
    owner = owner, coords = { x = x, y = y, z = z },
    radius = Util.toNumber(def.radius) or 1.5, distance = Util.toNumber(def.distance) or Config.Points.drawDistance,
    text = def.text, label3d = def.label3d, key = Util.toInt(def.key) or Config.Points.key,
    marker = type(m) == "table" and {
      type = Util.toInt(m.type) or 1,
      size = type(m.size) == "table" and m.size or { x = 1.0, y = 1.0, z = 0.6 },
      color = type(m.color) == "table" and m.color or { r = 61, g = 139, b = 255, a = 140 },
      bob = m.bob == true, rotate = m.rotate == true, offsetZ = Util.toNumber(m.offsetZ) or -0.95,
    } or nil,
    jobs = jobs, onDuty = def.onDuty == true, minGrade = Util.toInt(def.minGrade), dimension = Util.toInt(def.dimension),
    events = def.events == true, onFoot = def.onFoot == true,
  }
end

function Points.addClient(def, owner)
  if not enabled() then return nil, "points module disabled" end
  local p, err = clientDef(def, owner)
  if not p then return nil, err end
  Points.set(p)
  return p.localId
end

function Points.removeClient(id, owner)
  return Points.remove("c:" .. owner .. ":" .. tostring(id))
end

local function fire(p, action)
  if p.server then
    lsmp.emitServer("rlx:pointAction", p.id, action)
  elseif action == "press" or p.events then
    lsmp.emit("rlx:point:" .. p.owner .. ":" .. p.localId, action)
  end
end

---------------------------------------------------------------------------
-- Blips
---------------------------------------------------------------------------

-- Radius blips (circles) are kept apart, per radius: a hidden one is reused
-- for the next circle of the same size.
Points.freeRadius = {}
local function radiusKey(r) return tostring(math.floor(r * 10 + 0.5)) end

-- Game natives by name, looked up once (missing in a build: false).
local nativeLookup = {}
local function tryNative(name, ...)
  local okF, f = true, nativeLookup[name]
  if f == nil then
    local okL, g = pcall(function() return _G[name] end)
    f = okL and type(g) == "function" and g or false
    nativeLookup[name] = f
  end
  if not okF or type(f) ~= "function" then return nil end
  local ok, res = pcall(f, ...)
  return ok and res or nil
end

local function makeBlip(b)
  local handle
  if b.radius then
    local pool = Points.freeRadius[radiusKey(b.radius)]
    handle = pool and table.remove(pool)
    if handle then
      setBlipCoords(handle, b.coords.x, b.coords.y, b.coords.z)
      setBlipDisplay(handle, 4)
    else
      handle = addBlipForRadius(b.coords.x, b.coords.y, b.coords.z, b.radius + 0.0)
    end
  else
    handle = table.remove(Points.freeBlips)
    if handle then
      setBlipCoords(handle, b.coords.x, b.coords.y, b.coords.z)
      setBlipDisplay(handle, 4)
    else
      handle = addBlipForCoord(b.coords.x, b.coords.y, b.coords.z)
    end
    setBlipSprite(handle, b.sprite or 1)
    setBlipScale(handle, (b.scale or 0.8) + 0.0)
    setBlipAsShortRange(handle, b.shortRange ~= false)
    beginTextCommandSetBlipName("STRING")
    addTextComponentSubstringPlayerName(tostring(b.label or ""))
    endTextCommandSetBlipName(handle)
  end
  setBlipColour(handle, b.color or 0)
  setBlipAlpha(handle, b.alpha or (b.radius and 110 or 255))
  -- A reused blip forgets the previous one's flashing and route.
  tryNative("setBlipFlashes", handle, b.flash ~= nil and b.flash ~= false)
  if not b.radius then tryNative("setBlipRoute", handle, b.route == true) end
  if b.route and b.routeColor then tryNative("setBlipRouteColour", handle, b.routeColor) end
  if b.priority then tryNative("setBlipPriority", handle, b.priority) end
  return handle
end

local function hideBlip(handle, def)
  tryNative("setBlipFlashes", handle, false)
  if def and not def.radius then tryNative("setBlipRoute", handle, false) end
  setBlipDisplay(handle, 0)
  tryNative("removeBlip", handle)
  if tryNative("doesBlipExist", handle) ~= true then return end
  if def and def.radius then
    local key = radiusKey(def.radius)
    Points.freeRadius[key] = Points.freeRadius[key] or {}
    table.insert(Points.freeRadius[key], handle)
  else
    Points.freeBlips[#Points.freeBlips + 1] = handle
  end
end

function Points.setBlip(b)
  if type(b) ~= "table" or not b.id then return end
  Points.removeBlip(b.id)
  local entry = { def = b, born = lsmp.getTickCount() }
  Points.blips[b.id] = entry
  Points.refreshBlip(entry)
end

-- Animations of client blips: flashing that stops, circles that pulse, blips
-- that go away after `duration` ms.
lsmp.createThread(function()
  while true do
    local now = lsmp.getTickCount()
    local busy = false
    for id, e in pairs(Points.blips) do
      local d = e.def
      if d.duration and now - e.born > d.duration then
        Points.removeBlip(id)
      elseif e.handle then
        if type(d.flash) == "number" and not e.flashDone and now - e.born > d.flash then
          e.flashDone = true
          tryNative("setBlipFlashes", e.handle, false)
        end
        if d.pulse and d.radius then
          busy = true
          local stop = type(d.pulse) == "number" and now - e.born > d.pulse
          local base = d.alpha or 110
          local a = stop and math.floor(base * 0.6) or math.floor(base * (0.25 + 0.75 * math.abs(math.sin((now - e.born) / 450))))
          setBlipAlpha(e.handle, a)
          if stop then d.pulse = nil end
        end
      end
    end
    lsmp.wait(busy and 40 or 250)
  end
end)

function Points.refreshBlip(entry)
  local show = allowed({ jobs = entry.def.jobs })
  if show and not entry.handle then entry.handle = makeBlip(entry.def)
  elseif not show and entry.handle then hideBlip(entry.handle, entry.def); entry.handle = nil end
end

function Points.removeBlip(id)
  local entry = Points.blips[id]
  if not entry then return false end
  if entry.handle then hideBlip(entry.handle, entry.def) end
  Points.blips[id] = nil
  return true
end

-- Client blip (RLX.AddBlip in a client script). Besides coords, sprite, color,
-- scale, label, shortRange, job: radius (a circle), alpha, flash (true, or ms
-- of flashing), pulse (circle: true, or ms of pulsing), route (GPS route,
-- routeColor), priority, duration (ms, then removed by itself).
function Points.addClientBlip(def, owner)
  if not enabled() or type(def) ~= "table" or type(def.coords) ~= "table" then return nil end
  local x, y, z = Util.toNumber(def.coords.x), Util.toNumber(def.coords.y), Util.toNumber(def.coords.z)
  if not x or not y then return nil end
  Points.nextId = Points.nextId + 1
  local id = "c:" .. owner .. ":" .. tostring(def.id or ("b" .. Points.nextId))
  local jobs
  if type(def.job) == "string" then jobs = { def.job } elseif type(def.job) == "table" then jobs = def.job end
  local flash = def.flash
  if flash ~= true then flash = Util.toInt(flash) end
  local pulse = def.pulse
  if pulse ~= true then pulse = Util.toInt(pulse) end
  local radius = Util.toNumber(def.radius)
  Points.setBlip({
    id = id, coords = { x = x, y = y, z = z or 0.0 }, sprite = Util.toInt(def.sprite), color = Util.toInt(def.color), scale = Util.toNumber(def.scale),
    label = def.label, shortRange = def.shortRange, jobs = jobs,
    radius = radius and math.max(1.0, math.min(radius, 5000.0)) or nil, alpha = Util.toInt(def.alpha),
    flash = flash, pulse = pulse, route = def.route == true, routeColor = Util.toInt(def.routeColor),
    priority = Util.toInt(def.priority), duration = Util.toInt(def.duration),
  })
  return tostring(def.id or ("b" .. Points.nextId))
end

function Points.removeClientBlip(id, owner) return Points.removeBlip("c:" .. owner .. ":" .. tostring(id)) end

-- Job changed: restricted blips appear or disappear.
lsmp.on("rlx:setJob", function() for _, e in pairs(Points.blips) do Points.refreshBlip(e) end end)
lsmp.on("rlx:playerLoaded", function() for _, e in pairs(Points.blips) do Points.refreshBlip(e) end end)

---------------------------------------------------------------------------
-- Loops: nearby points (4 times a second), drawing (every frame)
---------------------------------------------------------------------------

lsmp.createThread(function()
  while true do
    lsmp.wait(250)
    if enabled() and Client.data then
      local ped = playerPedId()
      local c = getEntityCoords(ped, true)
      local inVeh = isPedInAnyVehicle(ped, false)
      local near = {}
      local inside, insideD
      for _, p in pairs(Points.list) do
        local d = Util.distance(c, p.coords)
        if d <= p.distance and allowed(p) then
          near[#near + 1] = p
          if d <= p.radius and not (p.onFoot and inVeh) and (not insideD or d < insideD) then inside, insideD = p, d end
        end
      end
      Points.near = near
      if Client.dead then inside = nil end
      if inside ~= Points.inside then
        local old = Points.inside
        Points.inside = inside
        if old then
          if old.text then UIK.hideTextUI() end
          if old.events then fire(old, "exit") end
        end
        if inside then
          if inside.text then UIK.showTextUI(inside.text, inside.key) end
          if inside.events then fire(inside, "enter") end
        end
      end
    end
  end
end)

local function draw3d(p)
  local z = p.coords.z + 1.0
  setDrawOrigin(p.coords.x, p.coords.y, z, 0)
  setTextScale(0.35, 0.35)
  setTextFont(4)
  setTextProportional(true)
  setTextColour(255, 255, 255, 215)
  setTextCentre(true)
  setTextOutline()
  beginTextCommandDisplayText("STRING")
  addTextComponentSubstringPlayerName(p.label3d)
  endTextCommandDisplayText(0.0, 0.0, 0)
  clearDrawOrigin()
end

lsmp.onTick(function()
  if not enabled() or not Client.data then return end
  for _, p in ipairs(Points.near) do
    local m = p.marker
    if m then
      drawMarker(m.type, p.coords.x, p.coords.y, p.coords.z + m.offsetZ, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        m.size.x + 0.0, m.size.y + 0.0, m.size.z + 0.0, m.color.r, m.color.g, m.color.b, m.color.a, m.bob, true, 2, m.rotate)
    end
    if p.label3d then draw3d(p) end
  end
  local p = Points.inside
  -- (a page holding the keyboard keeps the game keys from coming through)
  if p and not Client.dead and isControlJustPressed(0, p.key) then fire(p, "press") end
end)

---------------------------------------------------------------------------
-- Server points and blips
---------------------------------------------------------------------------

lsmp.onServer("rlx:pointSet", function(p) p.server = true; Points.set(p) end)
lsmp.onServer("rlx:pointRemove", function(id) Points.remove(id) end)
lsmp.onServer("rlx:blipSet", function(b) Points.setBlip(b) end)
lsmp.onServer("rlx:blipRemove", function(id) Points.removeBlip(id) end)

lsmp.createThread(function()
  if not enabled() then return end
  local all = lsmp.callServer("rlx:points")
  if type(all) ~= "table" then return end
  for _, p in ipairs(all.points or {}) do p.server = true; Points.set(p) end
  for _, b in ipairs(all.blips or {}) do Points.setBlip(b) end
end)
