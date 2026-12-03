-- RLX: interaction points and blips declared by the server (points module).
--
--   RLX.AddPoint({ id = "garage_pillbox", coords = {x=..,y=..,z=..}, radius = 2.0,
--     text = "Open the garage", marker = { type = 36 }, job = "mechanic" },
--     function(source, action) ... end)          -- action : "press", "enter", "exit"
--   RLX.AddBlip({ id = "garage_pillbox", coords = ..., sprite = 357, color = 3, label = "Garage" })
--
-- Definitions go to every player; a press comes back to the
-- server, which checks the distance and the job before telling the
-- owning resource ("rlx:point:<resource>:<id>"). lib/rlx.lua handles it.

Points = { list = {}, blips = {}, nextId = 0 }

local function enabled() return Modules.on("points") end

local function cleanCoords(c)
  if not Util.isVec(c) then return nil end
  local x, y, z = Util.toNumber(c.x), Util.toNumber(c.y), Util.toNumber(c.z)
  if not x or not y or not z then return nil end
  return { x = x + 0.0, y = y + 0.0, z = z + 0.0 }
end

local function cleanColor(c, fallback)
  if type(c) ~= "table" then return fallback end
  return { r = Util.toInt(c.r) or fallback.r, g = Util.toInt(c.g) or fallback.g, b = Util.toInt(c.b) or fallback.b, a = Util.toInt(c.a) or fallback.a }
end

-- Shape shared by server and client points (client/points.lua uses it too).
function Points.clean(def, owner)
  if type(def) ~= "table" then return nil, "definition expected" end
  local coords = cleanCoords(def.coords)
  if not coords then return nil, "invalid coords" end
  local id = def.id ~= nil and tostring(def.id) or nil
  if not id then
    Points.nextId = Points.nextId + 1
    id = "p" .. Points.nextId
  end
  if not id:match("^[%w_%-%.:]+$") or #id > 64 then return nil, "invalid id" end
  local marker = nil
  if type(def.marker) == "table" then
    marker = {
      type = Util.toInt(def.marker.type) or 1,
      size = cleanCoords(def.marker.size) or { x = 1.0, y = 1.0, z = 0.6 },
      color = cleanColor(def.marker.color, { r = 61, g = 139, b = 255, a = 140 }),
      bob = def.marker.bob == true,
      rotate = def.marker.rotate == true,
      offsetZ = Util.toNumber(def.marker.offsetZ) or -0.95,
    }
  end
  local jobs = nil
  if type(def.job) == "string" then jobs = { def.job }
  elseif type(def.job) == "table" then jobs = {}; for _, j in ipairs(def.job) do jobs[#jobs + 1] = tostring(j) end end
  return {
    id = id, owner = owner, coords = coords,
    radius = math.max(0.3, Util.toNumber(def.radius) or 1.5),
    distance = math.max(1.0, Util.toNumber(def.distance) or Config.Points.drawDistance),
    text = def.text and tostring(def.text) or nil,
    label3d = def.label3d and tostring(def.label3d) or nil,
    key = Util.toInt(def.key) or Config.Points.key,
    marker = marker,
    jobs = jobs,
    onDuty = def.onDuty == true,
    minGrade = Util.toInt(def.minGrade),
    dimension = Util.toInt(def.dimension),
    events = def.events == true, -- also "enter" and "exit"
    onFoot = def.onFoot == true, -- on foot only
  }
end

local function forClients()
  local out = {}
  for _, p in pairs(Points.list) do out[#out + 1] = p end
  return out
end

-- Blips: since LS:MP 0.6.9, real server blips (lsmp.createBlip),
-- really deleted, restricted to a list of players, as a circle or an area,
-- or attached to an entity. Older server: the clients draw them.
Points.nativeBlips = Util.api("createBlip") ~= nil and Util.api("destroyBlip") ~= nil

local function blipsForClients()
  local out = {}
  if Points.nativeBlips then return out end
  for _, b in pairs(Points.blips) do out[#out + 1] = b end
  return out
end

-- The players who see a restricted blip (job, gang, on duty, grade).
local function blipAudience(b)
  if b.players then return b.players end
  if not b.jobs then return nil end
  local list = {}
  for src in pairs(Players) do
    if Points.allowed(b, src) then list[#list + 1] = src end
  end
  return list
end

local function sameList(a, b)
  if a == nil or b == nil then return a == b end
  if #a ~= #b then return false end
  local set = {}
  for _, v in ipairs(a) do set[v] = true end
  for _, v in ipairs(b) do if not set[v] then return false end end
  return true
end

local function destroyNative(b)
  if b.native then pcall(lsmp.destroyBlip, b.native) end
  b.native = nil
end

local function buildNative(b)
  local audience = blipAudience(b)
  -- Restricted and nobody may see it: no blip for now.
  if audience and #audience == 0 then
    destroyNative(b)
    b.audience = audience
    return true
  end
  if b.native and sameList(audience, b.audience) then return true end
  destroyNative(b)
  local def = {
    sprite = b.sprite, color = b.color, scale = b.scale, alpha = b.alpha, name = b.label:sub(1, 63),
    shortRange = b.shortRange, rotation = b.rotation, players = audience, dimension = b.dimension,
  }
  if b.entity then def.entity = b.entity else def.position = b.coords end
  if b.radius then def.radius = b.radius elseif b.width and b.height then def.width, def.height = b.width, b.height end
  local ok, id, err = pcall(lsmp.createBlip, def)
  if not ok or not id then
    lsmp.warn("[RLX] blip " .. b.id .. ": " .. tostring(ok and err or id))
    return false
  end
  b.native, b.audience = id, audience
  return true
end

-- Job, gang or duty changed, arrival, departure: restricted blips follow.
function Points.refreshBlips()
  if not Points.nativeBlips then return end
  for _, b in pairs(Points.blips) do
    if b.jobs and not b.players then buildNative(b) end
  end
end

for _, ev in ipairs({ "rlx:playerLoaded", "rlx:playerLogout", "rlx:jobChanged", "rlx:gangChanged", "rlx:dutyChanged" }) do
  lsmp.on(ev, function() Points.refreshBlips() end)
end
lsmp.on("playerLeave", function() setTimeout(Points.refreshBlips, 500) end)
---------------------------------------------------------------------------
-- Moved points: the staff moves a point in game (/movepoint) when the
-- resource's position is in a wall or not where they want it. Kept in rlx's
-- storage ("pointMoves"), applied over the resource's coords, with the blip
-- of the same id.
---------------------------------------------------------------------------

local function loadMoves()
  local ok, m = pcall(lsmp.storage.get, "pointMoves")
  return ok and type(m) == "table" and m or {}
end
Points.moves = loadMoves()

local function saveMoves() pcall(lsmp.storage.set, "pointMoves", Points.moves) end

function Points.add(def, owner)
  if not enabled() then return nil, "points module disabled" end
  local p, err = Points.clean(def, owner)
  if not p then return nil, err end
  p.server = true
  local mv = Points.moves[p.id]
  if type(mv) == "table" and Util.toNumber(mv.x) then
    p.origin = p.coords
    p.coords = { x = mv.x + 0.0, y = mv.y + 0.0, z = mv.z + 0.0 }
  end
  Points.list[p.id] = p
  lsmp.emitAllClients("rlx:pointSet", p)
  return p.id
end

-- The coords in force of a point (moved or not), or nil.
function Points.coordsOf(id)
  local p = Points.list[tostring(id)]
  return p and Util.deepCopy(p.coords) or nil
end

-- Moves a point (and its blip) to coords; nil coords: back to the resource's place.
function Points.move(id, coords)
  id = tostring(id)
  local p = Points.list[id]
  if not p then return false, "unknown point" end
  if coords == nil then
    Points.moves[id] = nil
    if p.origin then p.coords, p.origin = p.origin, nil end
  else
    local c = cleanCoords(coords)
    if not c then return false, "invalid coords" end
    Points.moves[id] = { x = c.x, y = c.y, z = c.z }
    p.origin = p.origin or p.coords
    p.coords = c
  end
  saveMoves()
  lsmp.emitAllClients("rlx:pointSet", p)
  local b = Points.blips[id]
  if b and not b.entity then
    b.origin = b.origin or b.coords
    b.coords = coords and Util.deepCopy(p.coords) or b.origin
    if coords == nil then b.origin = nil end
    if Points.nativeBlips then destroyNative(b); buildNative(b) else lsmp.emitAllClients("rlx:blipSet", b) end
  end
  lsmp.emit("rlx:pointMoved", id, Util.deepCopy(p.coords), coords == nil)
  return true
end

-- The points around a position, closest first: { id, owner, coords, distance, moved, text }.
function Points.near(coords, radius)
  local c = cleanCoords(coords)
  if not c then return {} end
  local out = {}
  for id, p in pairs(Points.list) do
    local d = Util.distance(c, p.coords)
    if d <= (radius or 50.0) then
      out[#out + 1] = { id = id, owner = p.owner, coords = p.coords, distance = d, moved = p.origin ~= nil, text = p.text }
    end
  end
  table.sort(out, function(a, b) return a.distance < b.distance end)
  return out
end

function Points.remove(id)
  if not Points.list[id] then return false end
  Points.list[id] = nil
  lsmp.emitAllClients("rlx:pointRemove", id)
  return true
end

-- def: coords (or entity = netId), sprite, color, scale, label, shortRange,
-- job (name or list), onDuty, minGrade, players (list of sources), alpha,
-- radius (circle) or width + height (area), rotation, dimension.
function Points.addBlip(def, owner)
  if not enabled() then return nil, "points module disabled" end
  if type(def) ~= "table" then return nil, "definition expected" end
  local entity = Util.toInt(def.entity)
  local coords = cleanCoords(def.coords)
  if not coords and not entity then return nil, "invalid coords" end
  if not Points.nativeBlips and not coords then return nil, "invalid coords" end
  Points.nextId = Points.nextId + 1
  local id = def.id ~= nil and tostring(def.id) or ("b" .. Points.nextId)
  local jobs = nil
  if type(def.job) == "string" then jobs = { def.job } elseif type(def.job) == "table" then jobs = def.job end
  local players = nil
  if type(def.players) == "table" then
    players = {}
    for _, s in ipairs(def.players) do if Util.toInt(s) then players[#players + 1] = Util.toInt(s) end end
  end
  local b = {
    id = id, owner = owner, coords = coords or { x = 0.0, y = 0.0, z = 0.0 }, entity = entity,
    sprite = Util.clamp(Util.toInt(def.sprite) or 1, 0, 1023), color = Util.clamp(Util.toInt(def.color) or 0, 0, 255),
    scale = Util.toNumber(def.scale) or 0.8, label = tostring(def.label or def.name or id),
    shortRange = def.shortRange ~= false, jobs = jobs, players = players,
    onDuty = def.onDuty == true, minGrade = Util.toInt(def.minGrade),
    alpha = Util.toInt(def.alpha), radius = Util.toNumber(def.radius),
    width = Util.toNumber(def.width), height = Util.toNumber(def.height),
    rotation = Util.toNumber(def.rotation), dimension = Util.toInt(def.dimension),
  }
  local mv = not entity and Points.moves[id]
  if type(mv) == "table" and Util.toNumber(mv.x) then
    b.origin = b.coords
    b.coords = { x = mv.x + 0.0, y = mv.y + 0.0, z = mv.z + 0.0 }
  end
  if Points.blips[id] then Points.removeBlip(id) end
  Points.blips[id] = b
  if Points.nativeBlips then
    if not buildNative(b) then Points.blips[id] = nil; return nil, "blip refused" end
  else
    lsmp.emitAllClients("rlx:blipSet", b)
  end
  return id
end

function Points.removeBlip(id)
  local b = Points.blips[id]
  if not b then return false end
  Points.blips[id] = nil
  if Points.nativeBlips then
    destroyNative(b)
  else
    lsmp.emitAllClients("rlx:blipRemove", id)
  end
  return true
end

-- Change a blip's icon (native blip: without recreating it).
function Points.setBlipSprite(id, sprite)
  local b = Points.blips[tostring(id)]
  sprite = Util.toInt(sprite)
  if not b or not sprite then return false end
  b.sprite = Util.clamp(sprite, 0, 1023)
  if Points.nativeBlips then
    local set = Util.api("setBlipSprite")
    return b.native == nil or (set ~= nil and set(b.native, b.sprite) == true)
  end
  lsmp.emitAllClients("rlx:blipSet", b)
  return true
end

-- Is the player allowed to use this point?
function Points.allowed(p, src)
  if not p.jobs then return true end
  local P = Players[src]
  if not P then return false end
  for _, j in ipairs(p.jobs) do
    if P.job == j or P.gang == j then
      if p.onDuty and P.job == j and not P.onDuty then return false end
      if p.minGrade and P.job == j and P.jobGrade < p.minGrade then return false end
      return true
    end
  end
  return false
end

lsmp.onCall("rlx:points", function()
  return { points = forClients(), blips = blipsForClients() }
end)

local lastAction = {}
lsmp.onClient("rlx:pointAction", function(src, id, action)
  local p = Points.list[tostring(id)]
  if not p or (action ~= "press" and action ~= "enter" and action ~= "exit") then return end
  if action ~= "press" and not p.events then return end
  -- No more than 10 actions per second per player.
  local t = lsmp.getTickCount()
  local la = lastAction[src]
  if not la or t - la.start > 1000 then la = { start = t, n = 0 }; lastAction[src] = la end
  la.n = la.n + 1
  if la.n > 10 then return end
  if action == "press" then
    if not Points.allowed(p, src) then return end
    local ped = lsmp.getPlayerPed(src)
    local c = ped and lsmp.getEntityCoords(ped)
    if not c or Util.distance(c, p.coords) > p.radius + 3.0 then return end
    if p.dimension and lsmp.getPlayerDimension(src) ~= p.dimension then return end
    if p.onFoot and lsmp.getVehiclePedIsIn(ped) then return end
  end
  lsmp.emit("rlx:point:" .. tostring(p.owner) .. ":" .. p.id, src, action)
end)

lsmp.on("playerLeave", function(src) lastAction[src] = nil end)

-- A resource stops: its points and blips go.
function Points.unregisterResource(resource)
  for id, p in pairs(Points.list) do if p.owner == resource then Points.remove(id) end end
  for id, b in pairs(Points.blips) do if b.owner == resource then Points.removeBlip(id) end end
end
