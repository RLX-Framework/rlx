-- RLX (server): routes of checkpoints (deliveries, races, a driving school, a
-- taxi fare, a treasure hunt). The SERVER decides when a checkpoint is passed,
-- from the player's real position: the segment walked or driven since the last
-- check must touch the checkpoint (nothing is missed at high speed, and a client
-- cannot pass them for itself). The player sees GTA's checkpoints, a blip and
-- the GPS line (client/cinema.lua).
--
--   RLX.StartRoute(source, {
--     id = "delivery",
--     points = { { x, y, z }, ... },      -- in order (2 to 200)
--     radius = 6.0,                        -- how close counts as passed
--     kind = "ground",                     -- the look: ground, air, water, flag, ring
--     vehicle = true,                      -- must be in a vehicle to pass them
--     laps = 1, timeLimit = 300,           -- seconds (fail "time")
--     blip = true, gps = true, color = { r = 240, g = 200, b = 80 },
--   }, function(source, event, info) end)
--   -- "point" { index, total, lap, time }  "finish" { time }  "fail" { reason }
--   -- reasons: time, stopped, replaced, died, left, unloaded
--   RLX.StopRoute(source)          RLX.GetRoute(source)

Routes = { active = {} } -- [source] = route

local KINDS = { ground = true, air = true, water = true, flag = true, ring = true }

local function segDistance(a, b, p)
  local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
  local len2 = dx * dx + dy * dy + dz * dz
  local t = 0.0
  if len2 > 0 then t = math.max(0.0, math.min(1.0, ((p.x - a.x) * dx + (p.y - a.y) * dy + (p.z - a.z) * dz) / len2)) end
  local cx, cy, cz = a.x + dx * t, a.y + dy * t, a.z + dz * t
  return math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2 + (p.z - cz) ^ 2)
end

local function elapsed(r) return lsmp.nowMs() - r.startedAt end

-- What the player's game shows: the checkpoint to reach and the one after.
local function show(r)
  local total = #r.points
  local i = r.index
  local nextI = i + 1
  if nextI > total then nextI = (r.lap < r.laps) and 1 or nil end
  lsmp.emitClient(r.source, "rlx:route", {
    id = r.id, index = i, total = total, lap = r.lap, laps = r.laps,
    point = r.points[i], nextPoint = nextI and r.points[nextI] or false,
    last = (i == total and r.lap == r.laps), radius = r.radius, kind = r.kind,
    blip = r.blip, gps = r.gps, color = r.color,
    timeLeft = r.timeLimit and math.max(0, r.timeLimit * 1000 - elapsed(r)) or false,
  })
end

local function finish(r, event, info)
  if Routes.active[r.source] == r then Routes.active[r.source] = nil end
  if lsmp.playerExists(r.source) then
    lsmp.emitClient(r.source, "rlx:route", false)
    if info.reason ~= "replaced" and info.reason ~= "unloaded" then lsmp.emitClient(r.source, "rlx:routeDone", event == "finish") end
  end
  lsmp.emit("rlx:route:" .. r.owner .. ":" .. r.id, r.source, event, info)
  lsmp.emit("rlx:routeEnded", r.source, r.owner, r.id, event, info)
end

function Routes.start(src, def, owner)
  src = Util.toInt(src)
  if not src or not Players[src] or type(def) ~= "table" or type(def.points) ~= "table" then return nil, "player and points expected" end
  local pts = {}
  for i, p in ipairs(def.points) do
    local v = Util.vec(p)
    if not v then return nil, "invalid point: " .. i .. ": { x, y, z } expected" end
    pts[i] = v
    if i >= 200 then break end
  end
  if #pts < 1 then return nil, "at least one point" end
  local old = Routes.active[src]
  if old then finish(old, "fail", { reason = "replaced" }) end
  local r = {
    source = src, owner = owner, id = tostring(def.id or "route"), points = pts, index = 1, lap = 1,
    laps = Util.clamp(Util.toInt(def.laps) or 1, 1, 50),
    radius = Util.clamp(Util.toNumber(def.radius) or 6.0, 1.0, 50.0),
    kind = KINDS[def.kind] and def.kind or "ground",
    vehicle = def.vehicle == true, timeLimit = Util.toInt(def.timeLimit),
    blip = def.blip ~= false, gps = def.gps ~= false,
    color = type(def.color) == "table" and { r = Util.toInt(def.color.r or def.color[1]) or 240, g = Util.toInt(def.color.g or def.color[2]) or 200, b = Util.toInt(def.color.b or def.color[3]) or 80 } or { r = 240, g = 200, b = 80 },
    startedAt = lsmp.nowMs(),
  }
  local ped = lsmp.getPlayerPed(src)
  r.last = ped and Util.vec(lsmp.getEntityCoords(ped)) or nil
  Routes.active[src] = r
  show(r)
  return r.id
end

function Routes.stop(src, reason)
  local r = Routes.active[Util.toInt(src) or -1]
  if not r then return false end
  finish(r, "fail", { reason = reason or "stopped" })
  return true
end

function Routes.get(src)
  local r = Routes.active[Util.toInt(src) or -1]
  if not r then return nil end
  return { id = r.id, owner = r.owner, index = r.index, total = #r.points, lap = r.lap, laps = r.laps, time = elapsed(r) }
end

function Routes.tick()
  for src, r in pairs(Routes.active) do
    local P = Players[src]
    local ped = P and lsmp.getPlayerPed(src)
    local here = ped and Util.vec(lsmp.getEntityCoords(ped))
    if not P then
      finish(r, "fail", { reason = "left" })
    elseif P:isDead() then
      finish(r, "fail", { reason = "died" })
    elseif r.timeLimit and elapsed(r) > r.timeLimit * 1000 then
      finish(r, "fail", { reason = "time" })
    elseif here then
      local from = r.last or here
      r.last = here
      local okVehicle = true
      if r.vehicle then
        local get = Util.api("getVehiclePedIsIn")
        local okV, veh = false, nil
        if get then okV, veh = pcall(get, ped) end
        okVehicle = okV and veh ~= nil and veh ~= 0
      end
      -- Several checkpoints may be passed in one step (close together).
      local guard = 0
      while okVehicle and Routes.active[src] == r and guard < 5 and segDistance(from, here, r.points[r.index]) <= r.radius do
        guard = guard + 1
        local info = { index = r.index, total = #r.points, lap = r.lap, time = elapsed(r) }
        lsmp.emit("rlx:route:" .. r.owner .. ":" .. r.id, src, "point", info)
        if r.index >= #r.points then
          if r.lap >= r.laps then
            finish(r, "finish", { time = elapsed(r) })
            break
          end
          r.lap, r.index = r.lap + 1, 1
        else
          r.index = r.index + 1
        end
        show(r)
      end
    end
  end
end

setInterval(function() if next(Routes.active) then lsmp.createThread(Routes.tick) end end, 400)

lsmp.on("rlx:playerUnloading", function(src) local r = Routes.active[src]; if r then finish(r, "fail", { reason = "unloaded" }) end end)
lsmp.on("playerLeave", function(src) local r = Routes.active[src]; if r then finish(r, "fail", { reason = "left" }) end end)
lsmp.on("resourceStop", function(name)
  for _, r in pairs(Routes.active) do
    if r.owner == name or name == "rlx" then
      Routes.active[r.source] = nil
      if lsmp.playerExists(r.source) then lsmp.emitClient(r.source, "rlx:route", false) end
    end
  end
end)
