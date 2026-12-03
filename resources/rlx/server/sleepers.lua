-- RLX (server): characters asleep (Config.Sleepers). When a player
-- disconnects, their character stays in the world where they left it, asleep,
-- dressed as they were, until they come back (then it wakes up: the player
-- takes it back at that place). Kept across restarts of the server.
--
--   RLX.GetSleepers()              -> { { citizenid, name, coords, heading, dimension, since } }
--   RLX.GetSleeper(citizenid)      RLX.RemoveSleeper(citizenid)
-- The NPC is an RLX.AddPed (id "sleeper:<citizenid>", data.sleeper = citizenid):
-- RLX.AddTarget({ meta = { key = "rlx:ped" } }) or RLX.GetPedFromEntity work on it.
-- Events: rlx:sleeperAdded (citizenid), rlx:sleeperRemoved (citizenid, why).

Sleepers = { list = {} }

local function enabled() return Modules.on("sleepers") and Modules.on("peds") and type(Config.Sleepers) == "table" end
local function pedId(cid) return "sleeper:" .. cid end

local function save()
  local out = {}
  for cid, s in pairs(Sleepers.list) do out[cid] = s end
  pcall(lsmp.storage.set, "sleepers", out)
end

local function spawn(s)
  local cfg = Config.Sleepers
  local id, err = Peds.add({
    id = pedId(s.citizenid), model = s.model, coords = s.coords, heading = s.heading or 0.0,
    behavior = "idle", anim = (not cfg.scenario) and cfg.anim or nil, scenario = cfg.scenario,
    invincible = cfg.invincible ~= false, calm = true, frozen = true, dimension = s.dimension or 0,
    data = { sleeper = s.citizenid, name = s.name },
  }, "rlx")
  if not id then lsmp.warn("[RLX] sleeper " .. s.citizenid .. ": " .. tostring(err)) end
  return id
end

function Sleepers.add(P, spawnNow)
  if not enabled() or not P or P.guest then return false end
  -- At home (a property): no sleeper; they come back inside.
  if P.metadata and P.metadata.property and Modules.on("properties") then return false end
  local live = lsmp.playerExists(P.source) and P:getCoords() or nil
  local c = Util.vec(live) or Util.vec(P.position)
  if not c then return false end
  -- In a vehicle: beside it rather than inside. (On a disconnection the ped
  -- is often already gone: number 0, nothing to ask.)
  local ped = lsmp.playerExists(P.source) and lsmp.getPlayerPed(P.source) or nil
  if ped and ped ~= 0 and Util.api("getVehiclePedIsIn") then
    local okV, veh = pcall(lsmp.getVehiclePedIsIn, ped)
    if okV and veh and veh ~= 0 then c = { x = c.x + 2.0, y = c.y, z = c.z } end
  end
  -- A resource can refuse it (its own persistence) or move it.
  local data = Hooks.run("sleeper", { source = P.source, citizenid = P.citizenid, coords = { x = c.x, y = c.y, z = c.z } }, { "citizenid" })
  if not data then return false end
  c = Util.vec(data.coords) or c
  local s = {
    citizenid = P.citizenid, name = P:getName(), sex = P.sex, model = Config.Models[P.sex] or Config.Models.m,
    coords = { x = c.x + 0.0, y = c.y + 0.0, z = c.z + 0.0 }, heading = Util.toNumber(Util.field(live or P.position, "heading")) or 0.0,
    dimension = lsmp.playerExists(P.source) and lsmp.getPlayerDimension(P.source) or 0,
    since = lsmp.nowMs(),
  }
  Sleepers.list[s.citizenid] = s
  save()
  if spawnNow ~= false then spawn(s) end
  lsmp.emit("rlx:sleeperAdded", s.citizenid)
  return true
end

function Sleepers.remove(cid, why)
  cid = tostring(cid)
  if not Sleepers.list[cid] then return false end
  Sleepers.list[cid] = nil
  save()
  Peds.remove(pedId(cid))
  lsmp.emit("rlx:sleeperRemoved", cid, why or "removed")
  return true
end

function Sleepers.all()
  local out = {}
  for _, s in pairs(Sleepers.list) do
    out[#out + 1] = { citizenid = s.citizenid, name = s.name, coords = Util.deepCopy(s.coords), heading = s.heading, dimension = s.dimension, since = s.since }
  end
  table.sort(out, function(a, b) return a.since < b.since end)
  return out
end

-- The player leaves (or goes back to the character screen): their character
-- falls asleep. At shutdown it is only noted (it comes back with the server).
lsmp.on("rlx:playerUnloading", function(src, reason)
  if not enabled() then return end
  reason = tostring(reason or "")
  local leaving = reason:find("^leave:") ~= nil
  if not leaving and not (reason == "logout" and Config.Sleepers.onLogout) then return end
  local P = Players[src]
  if not P then return end
  local shutdown = reason == "leave:shutdown" or Core.stopping
  Sleepers.add(P, not shutdown)
end)

-- Back in game: the sleeper wakes up (the player is where it slept).
lsmp.on("rlx:playerLoaded", function(src, charId, cid)
  if cid and Sleepers.list[cid] then Sleepers.remove(cid, "woke") end
end)

-- The skin of a sleeper, for the clients that see it (client/sleepers.lua).
lsmp.onCall("rlx:sleeperSkin", function(source, cid)
  local s = Sleepers.list[tostring(cid)]
  if not s then return nil end
  if s.skin == nil then
    local rows = DB.run("sleeper_skin", { s.citizenid })
    s.skin = rows and rows[1] and DB.decode(rows[1].skin, {}) or {}
  end
  return { skin = s.skin, sex = s.sex }
end)
DB.SQL.sleeper_skin = "SELECT skin FROM rlx_characters WHERE citizenid = ?"

-- At start: the sleepers come back; the old ones go.
lsmp.createThread(function()
  if not enabled() then return end
  local ok, saved = pcall(lsmp.storage.get, "sleepers")
  if not ok or type(saved) ~= "table" then return end
  local hours = Util.toNumber(Config.Sleepers.hours) or 0
  local now = lsmp.nowMs()
  for cid, s in pairs(saved) do
    if type(s) == "table" and Util.vec(s.coords) and (hours <= 0 or now - (Util.toNumber(s.since) or now) < hours * 3600000) then
      s.skin = nil
      Sleepers.list[cid] = s
      -- Already in game (hot reload of rlx with the player connected)? Not asleep.
      if not PlayerByCitizen[cid] then spawn(s) end
    end
  end
  save()
end)

setInterval(function()
  local hours = Util.toNumber(Config.Sleepers and Config.Sleepers.hours) or 0
  if hours <= 0 then return end
  local now = lsmp.nowMs()
  for cid, s in pairs(Sleepers.list) do
    if now - (s.since or now) > hours * 3600000 then lsmp.createThread(function() Sleepers.remove(cid, "expired") end) end
  end
end, 600000)
