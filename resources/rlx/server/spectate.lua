-- RLX: spectating. A player's camera follows another player, live: their own
-- character waits frozen out of sight, under the one they watch, so the game
-- keeps everything around loaded. Everything is put back when it stops.
--
--   RLX.SpectatePlayer(watcher, target)   -- server
--   RLX.StopSpectating(watcher)
--   RLX.GetSpectating(watcher)            -- the target, or nil
-- Events: rlx:spectateStarted (watcher, target), rlx:spectateStopped (watcher, target).

Spectate = { by = {} } -- [watcher] = { target, coords, dim }

local BELOW = 40.0 -- meters under the target

local function coordsOf(src)
  local ped = lsmp.playerExists(src) and lsmp.getPlayerPed(src)
  local c = ped and lsmp.getEntityCoords(ped)
  if not c then return nil end
  local okH, h = pcall(function() return Util.api("getEntityHeading") and lsmp.getEntityHeading(ped) end)
  return { x = c.x, y = c.y, z = c.z, heading = okH and Util.toNumber(h) or nil }
end

local function moveTo(src, pos)
  local set = Util.api("setEntityCoords")
  local ped = lsmp.getPlayerPed(src)
  if set and ped and pcall(set, ped, pos, {}) then return end
  lsmp.emitClient(src, "rlx:teleport", pos.x, pos.y, pos.z, nil, false)
end

local function freeze(src, on)
  local control = Util.api("setPlayerControl")
  if control and pcall(control, src, not on) then return end
  lsmp.emitClient(src, "rlx:setFrozen", on)
end

local function setDim(src, dim)
  local set = Util.api("setPlayerDimension")
  if set and dim and lsmp.getPlayerDimension(src) ~= dim then pcall(set, src, dim) end
end

-- Under the target, in their dimension.
local function follow(watcher, s)
  local t = coordsOf(s.target)
  if not t then return false end
  setDim(watcher, lsmp.getPlayerDimension(s.target))
  local me = coordsOf(watcher)
  if not me or (me.x - t.x) ^ 2 + (me.y - t.y) ^ 2 > 25.0 ^ 2 or math.abs(me.z - (t.z - BELOW)) > 10.0 then
    moveTo(watcher, { x = t.x, y = t.y, z = t.z - BELOW })
  end
  return true
end

function Spectate.start(watcher, target)
  watcher, target = Util.toInt(watcher), Util.toInt(target)
  if not watcher or not target or watcher == target then return false, "two different players expected" end
  if not lsmp.playerExists(watcher) or not lsmp.playerExists(target) then return false, "player not connected" end
  local s = Spectate.by[watcher]
  if not s then
    local c = coordsOf(watcher)
    if not c then return false, "no position" end
    s = { coords = c, dim = lsmp.getPlayerDimension(watcher) }
    Spectate.by[watcher] = s
    freeze(watcher, true)
  end
  s.target = target
  if not follow(watcher, s) then Spectate.stop(watcher); return false, "target not in game" end
  lsmp.emitClient(watcher, "rlx:spectate", target)
  lsmp.emit("rlx:spectateStarted", watcher, target)
  return true
end

function Spectate.stop(watcher)
  watcher = Util.toInt(watcher)
  local s = watcher and Spectate.by[watcher]
  if not s then return false end
  Spectate.by[watcher] = nil
  if lsmp.playerExists(watcher) then
    lsmp.emitClient(watcher, "rlx:spectate", nil)
    setDim(watcher, s.dim)
    moveTo(watcher, s.coords)
    freeze(watcher, false)
  end
  lsmp.emit("rlx:spectateStopped", watcher, s.target)
  return true
end

function Spectate.get(watcher) local s = Spectate.by[Util.toInt(watcher) or -1]; return s and s.target or nil end

-- Where to save a spectator: where they were, not under the ground.
function Spectate.savedCoords(src) local s = Spectate.by[src]; return s and s.coords or nil end

setInterval(function()
  for watcher, s in pairs(Spectate.by) do
    if not lsmp.playerExists(watcher) then
      Spectate.by[watcher] = nil
    elseif not lsmp.playerExists(s.target) or not follow(watcher, s) then
      Spectate.stop(watcher)
    end
  end
end, 1000)

-- The spectator asks to stop (their key).
lsmp.onClient("rlx:spectateStop", function(src) Spectate.stop(src) end)

-- Leaving while spectating: their character is saved where they were.
lsmp.on("rlx:playerUnloading", function(src)
  local s = Spectate.by[src]
  local P = Players[src]
  if s and P then P.position = Util.deepCopy(s.coords) end
  Spectate.by[src] = nil
end)
lsmp.on("playerLeave", function(src)
  Spectate.by[src] = nil
  for watcher, s in pairs(Spectate.by) do if s.target == src then Spectate.stop(watcher) end end
end)
