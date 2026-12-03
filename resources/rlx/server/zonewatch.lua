-- RLX (server): zones watched by the server. A resource is told when a player
-- enters or leaves a zone, checked on the server from their real position
-- (a client cannot lie about it). Safe zones, territories, speed zones,
-- an event area, a payday at the office.
--
--   RLX.AddZoneTrigger({ id = "safe_pillbox", coords = { x, y, z }, radius = 40 }, function(source, event) end)
--   RLX.AddZoneTrigger({ id = "lot", box = { center = { x, y, z }, size = { x = 20, y = 10, z = 6 }, heading = 30 } }, fn)
--   RLX.AddZoneTrigger({ id = "turf", poly = { { x, y }, { x, y }, { x, y } }, minZ = 20, maxZ = 60 }, fn)
--   -- event: "enter" or "exit"; options: dimension, job (only players of a job).
--   RLX.RemoveZoneTrigger(id)    RLX.GetPlayersInZone(id)    RLX.IsPlayerInZone(source, id)

ZoneWatch = { list = {}, inside = {} } -- inside[key][source] = true

local function key(owner, id) return tostring(owner) .. ":" .. tostring(id) end

local function inPoly(pts, x, y)
  local inside, j = false, #pts
  for i = 1, #pts do
    local xi, yi, xj, yj = pts[i].x, pts[i].y, pts[j].x, pts[j].y
    if ((yi > y) ~= (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi) + xi) then inside = not inside end
    j = i
  end
  return inside
end

local function contains(z, p)
  if z.radius then return Util.distance(z.coords, p) <= z.radius end
  if z.box then
    local b = z.box
    local dx, dy = p.x - b.center.x, p.y - b.center.y
    local a = -math.rad(b.heading or 0)
    local lx, ly = dx * math.cos(a) - dy * math.sin(a), dx * math.sin(a) + dy * math.cos(a)
    return math.abs(lx) <= b.size.x / 2 and math.abs(ly) <= b.size.y / 2 and math.abs(p.z - b.center.z) <= (b.size.z or 10) / 2
  end
  if z.poly then
    if z.minZ and p.z < z.minZ then return false end
    if z.maxZ and p.z > z.maxZ then return false end
    return inPoly(z.poly, p.x, p.y)
  end
  return false
end

function ZoneWatch.add(def, owner)
  if type(def) ~= "table" or def.id == nil then return nil, "zone with an id expected" end
  local z = { id = tostring(def.id), owner = owner, dimension = Util.toInt(def.dimension), job = type(def.job) == "string" and def.job or nil }
  if def.radius then
    z.coords, z.radius = Util.vec(def.coords), Util.toNumber(def.radius)
    if not z.coords or not z.radius then return nil, "coords and radius expected" end
  elseif type(def.box) == "table" then
    local c, s = Util.vec(def.box.center or def.box.coords), Util.vec(def.box.size)
    if not c or not s then return nil, "box: center and size expected" end
    z.box = { center = c, size = s, heading = Util.toNumber(def.box.heading) or 0.0 }
  elseif type(def.poly) == "table" and #def.poly >= 3 then
    z.poly = {}
    for i, p in ipairs(def.poly) do
      local x, y = Util.toNumber(p.x or p[1]), Util.toNumber(p.y or p[2])
      if not x or not y then return nil, "poly: points { x, y } expected" end
      z.poly[i] = { x = x, y = y }
    end
    z.minZ, z.maxZ = Util.toNumber(def.minZ), Util.toNumber(def.maxZ)
  else
    return nil, "radius, box or poly expected"
  end
  local k = key(owner, z.id)
  ZoneWatch.list[k] = z
  ZoneWatch.inside[k] = ZoneWatch.inside[k] or {}
  return z.id
end

function ZoneWatch.remove(id, owner)
  local k = key(owner, id)
  local z = ZoneWatch.list[k]
  if not z then return false end
  for src in pairs(ZoneWatch.inside[k] or {}) do lsmp.emit("rlx:zone:" .. z.owner .. ":" .. z.id, src, "exit") end
  ZoneWatch.list[k], ZoneWatch.inside[k] = nil, nil
  return true
end

function ZoneWatch.players(id, owner)
  local out = {}
  for src in pairs(ZoneWatch.inside[key(owner, id)] or {}) do out[#out + 1] = src end
  table.sort(out)
  return out
end

function ZoneWatch.unregisterResource(resource)
  for k, z in pairs(ZoneWatch.list) do if z.owner == resource then ZoneWatch.list[k], ZoneWatch.inside[k] = nil, nil end end
end

function ZoneWatch.tick()
  if not next(ZoneWatch.list) then return end
  local pos = {}
  for src, P in pairs(Players) do
    local ped = lsmp.getPlayerPed(src)
    local c = ped and lsmp.getEntityCoords(ped)
    if c then pos[src] = { p = c, dim = lsmp.getPlayerDimension(src) or 0, job = P.job } end
  end
  for k, z in pairs(ZoneWatch.list) do
    local inside = ZoneWatch.inside[k]
    for src, info in pairs(pos) do
      local now = (not z.dimension or z.dimension == info.dim) and (not z.job or z.job == info.job) and contains(z, info.p)
      if now and not inside[src] then
        inside[src] = true
        lsmp.emit("rlx:zone:" .. z.owner .. ":" .. z.id, src, "enter")
      elseif not now and inside[src] then
        inside[src] = nil
        lsmp.emit("rlx:zone:" .. z.owner .. ":" .. z.id, src, "exit")
      end
    end
    for src in pairs(inside) do
      if not pos[src] then
        inside[src] = nil
        lsmp.emit("rlx:zone:" .. z.owner .. ":" .. z.id, src, "exit")
      end
    end
  end
end

setInterval(function() if next(ZoneWatch.list) then lsmp.createThread(ZoneWatch.tick) end end, 1000)
