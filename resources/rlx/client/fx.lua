-- RLX (client): what the server shows and plays (server/fx.lua): objects held
-- by players, particles, sounds, GTA's big messages, timers, the waypoint.

if lsmp.gameType() ~= "MP" then return end

-- Game natives by name, looked up once (missing in a build: nil).
local natCache = {}
local function nat(name, ...)
  local f = natCache[name]
  if f == nil then
    local okF, g = pcall(function() return _ENV[name] end)
    f = okF and type(g) == "function" and g or false
    natCache[name] = f
  end
  if not f then return nil end
  local ok, r = pcall(f, ...)
  if ok then return r end
end

local function handleOf(netId)
  local ok, h = pcall(lsmp.getEntityFromNetId, netId)
  if not ok or not h or h == 0 then return nil end
  return h
end

---------------------------------------------------------------------------
-- Objects held by a player (player meta "rlx:held", server/fx.lua).
-- Each client creates its own LOCAL object and attaches it to the holder's
-- ped: attaching a networked object crashed the game (null read). The object
-- is attached only once the game has fully built it (physics, drawable).
-- Local objects cannot be deleted under LS:MP: they are hidden and reused.
---------------------------------------------------------------------------

local RANGE = 120.0
local held = {}     -- "player:id" -> { h, hash, ped, sig }
local pool = {}     -- hash -> { hidden handles }

local function hideObject(h, hash)
  if not h or not nat("doesEntityExist", h) then return end
  nat("detachEntity", h, false, false)
  nat("setEntityVisible", h, false, false)
  nat("setEntityCollision", h, false, false)
  nat("freezeEntityPosition", h, true)
  local p = nat("getEntityCoords", h, false)
  if type(p) == "table" or type(p) == "userdata" then nat("setEntityCoordsNoOffset", h, p.x, p.y, -180.0, false, false, false) end
  pool[hash] = pool[hash] or {}
  table.insert(pool[hash], h)
end

local function release(key)
  local e = held[key]
  held[key] = nil
  if e and e.h then hideObject(e.h, e.hash) end
end

-- Built enough to be attached: exists, and has its physics and drawable
-- (natives missing in a build: a few frames instead).
local function ready(h)
  for i = 1, 60 do
    if not nat("doesEntityExist", h) then return false end
    local phys, draw = nat("doesEntityHavePhysics", h), nat("doesEntityHaveDrawable", h)
    if (phys == nil and draw == nil and i >= 8) or (phys ~= false and draw ~= false and i >= 3) then return true end
    lsmp.wait(0)
  end
  return false
end

local function objectFor(hash, at)
  local list = pool[hash]
  local h = list and table.remove(list)
  if h and nat("doesEntityExist", h) then
    nat("setEntityCoordsNoOffset", h, at.x, at.y, at.z, false, false, false)
    nat("setEntityVisible", h, true, false)
    return h
  end
  if not Game.requestModel(hash, 5000) then return nil end
  h = nat("createObject", hash, at.x, at.y, at.z, false, false, false)
  nat("setModelAsNoLongerNeeded", hash)
  if not h or h == 0 then return nil end
  nat("freezeEntityPosition", h, true)
  nat("setEntityCollision", h, false, false)
  return h
end

local function sigOf(a)
  local o, r = a.offset or {}, a.rot or {}
  return table.concat({ tostring(a.model), tostring(a.bone), o.x or 0, o.y or 0, o.z or 0, r.x or 0, r.y or 0, r.z or 0 }, "|")
end

local function attachTo(e, ped, a)
  local bone = nat("getPedBoneIndex", ped, a.bone or 28422) or 0
  local o, r = a.offset or {}, a.rot or {}
  nat("freezeEntityPosition", e.h, false)
  nat("attachEntityToEntity", e.h, ped, bone, (o.x or 0) + 0.0, (o.y or 0) + 0.0, (o.z or 0) + 0.0, (r.x or 0) + 0.0, (r.y or 0) + 0.0, (r.z or 0) + 0.0,
    true, true, false, true, 1, true)
  e.ped = ped
end

-- Who holds something (player meta "rlx:held"): only they are looked at,
-- not every player twice a second. Filled once by a scan, then by metaChange.
local holders, scanned = {}, false
lsmp.on("metaChange", function(_, pid, _, value) holders[pid] = type(value) == "table" or nil end, { scope = "player", key = "rlx:held" })

local function syncHeld()
  if not scanned then
    scanned = true
    for _, pid in ipairs(lsmp.getPlayers()) do
      local okM, list = pcall(lsmp.getPlayerMeta, pid, "rlx:held")
      if okM and type(list) == "table" then holders[pid] = true end
    end
  end
  if not next(holders) and not next(held) then return end
  local me = getEntityCoords(playerPedId(), true)
  local seen = {}
  for pid in pairs(holders) do
    local okM, list = pcall(lsmp.getPlayerMeta, pid, "rlx:held")
    local ped = type(list) == "table" and lsmp.getPlayerPed(pid) or nil
    if okM and ped and ped ~= 0 and nat("doesEntityExist", ped) then
      local pc = getEntityCoords(ped, true)
      if Util.distance(me, pc) <= RANGE then
        for _, a in ipairs(list) do
          local key = tostring(pid) .. ":" .. tostring(a.id)
          seen[key] = true
          local e, sig = held[key], sigOf(a)
          if e and e.sig ~= sig then release(key); e = nil end
          if not e then
            local hash = nat("getHashKey", a.model)
            local h = hash and hash ~= 0 and objectFor(hash, { x = pc.x, y = pc.y, z = pc.z - 8.0 })
            if h and ready(h) then
              e = { h = h, hash = hash, sig = sig }
              held[key] = e
              if nat("doesEntityExist", ped) then attachTo(e, ped, a) end
            elseif h then
              hideObject(h, hash)
            end
          elseif e.ped ~= ped or nat("isEntityAttachedToEntity", e.h, ped) == false then
            attachTo(e, ped, a)   -- a new ped (respawn, skin), or knocked off
          end
        end
      end
    end
  end
  for key in pairs(held) do if not seen[key] then release(key) end end
end

lsmp.createThread(function()
  while true do
    lsmp.wait(500)
    local ok, err = pcall(syncHeld)
    if not ok then lsmp.warn("[RLX] held objects: " .. tostring(err)) end
  end
end)

lsmp.on("resourceStop", function(name)
  if name ~= "rlx" then return end
  for key in pairs(held) do release(key) end
end)

---------------------------------------------------------------------------
-- Particles and sounds
---------------------------------------------------------------------------

local function loadAsset(asset)
  nat("requestNamedPtfxAsset", asset)
  for _ = 1, 150 do
    if nat("hasNamedPtfxAssetLoaded", asset) then return true end
    lsmp.wait(10)
  end
  return false
end

lsmp.onServer("rlx:fx", function(e)
  if type(e) ~= "table" or type(e.name) ~= "string" then return end
  lsmp.createThread(function()
    if not loadAsset(e.asset or "core") then return end
    nat("useParticleFxAsset", e.asset or "core")
    local o = e.offset or { x = 0, y = 0, z = 0 }
    local scale = (e.scale or 1.0) + 0.0
    local fx
    if e.entity then
      local h = handleOf(e.entity)
      if not h then return end
      if e.duration then
        fx = nat("startParticleFxLoopedOnEntity", e.name, h, o.x + 0.0, o.y + 0.0, o.z + 0.0, 0.0, 0.0, 0.0, scale, false, false, false)
      else
        nat("startParticleFxNonLoopedOnEntity", e.name, h, o.x + 0.0, o.y + 0.0, o.z + 0.0, 0.0, 0.0, 0.0, scale, false, false, false)
      end
    elseif e.coords then
      local c = e.coords
      if e.duration then
        fx = nat("startParticleFxLoopedAtCoord", e.name, c.x + 0.0, c.y + 0.0, c.z + 0.0, 0.0, 0.0, 0.0, scale, false, false, false, false)
      else
        nat("startParticleFxNonLoopedAtCoord", e.name, c.x + 0.0, c.y + 0.0, c.z + 0.0, 0.0, 0.0, 0.0, scale, false, false, false)
      end
    end
    if fx and e.color then nat("setParticleFxLoopedColour", fx, (e.color[1] or 255) / 255, (e.color[2] or 255) / 255, (e.color[3] or 255) / 255, false) end
    if fx and e.duration then
      lsmp.wait(math.max(100, e.duration))
      nat("stopParticleFxLooped", fx, false)
    end
  end)
end)

lsmp.onServer("rlx:sound", function(s)
  if type(s) ~= "table" or type(s.name) ~= "string" then return end
  if s.coords then
    nat("playSoundFromCoord", -1, s.name, s.coords.x + 0.0, s.coords.y + 0.0, s.coords.z + 0.0, s.set or 0, false, math.floor(s.range or 40), false)
  else
    nat("playSoundFrontend", -1, s.name, s.set or 0, true)
  end
end)

---------------------------------------------------------------------------
-- GTA's big message ("WASTED"-like shard), drawn by the game's scaleform.
---------------------------------------------------------------------------

ClientFx = {}
local big = nil
function ClientFx.bigMessage(m)
  if type(m) ~= "table" then return false end
  lsmp.createThread(function()
    local sf = nat("requestScaleformMovie", m.style == "mid" and "MIDSIZED_MESSAGE" or "MP_BIG_MESSAGE_FREEMODE")
    for _ = 1, 200 do
      if sf and nat("hasScaleformMovieLoaded", sf) then break end
      lsmp.wait(10)
    end
    if not sf or not nat("hasScaleformMovieLoaded", sf) then return end
    nat("beginScaleformMovieMethod", sf, m.style == "mid" and "SHOW_MIDSIZED_MESSAGE" or "SHOW_SHARD_CENTERED_MP_MESSAGE")
    nat("scaleformMovieMethodAddParamTextureNameString", m.title or "")
    nat("scaleformMovieMethodAddParamTextureNameString", m.text or "")
    nat("endScaleformMovieMethod")
    nat("playSoundFrontend", -1, "CHECKPOINT_PERFECT", "HUD_MINI_GAME_SOUNDSET", true)
    big = { sf = sf, untilAt = lsmp.getTickCount() + (m.duration or 4000) }
  end)
  return true
end
lsmp.onServer("rlx:bigMessage", function(m) ClientFx.bigMessage(m) end)

lsmp.onTick(function()
  if not big then return end
  if lsmp.getTickCount() > big.untilAt then
    nat("setScaleformMovieAsNoLongerNeeded", big.sf)
    big = nil
    return
  end
  nat("drawScaleformMovieFullscreen", big.sf, 255, 255, 255, 255, 0)
end)

---------------------------------------------------------------------------
-- Timers (drawn by the "ui" resource: local event "rlx:ui:timer") and waypoint
---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- Sounds and music of RLX.PlayAudio: played by the interface page (local
-- event "rlx:ui:audio"); the volume follows the distance to the source.
---------------------------------------------------------------------------

local audios = {} -- id -> { base, coords, entity, player, range, last }

local function sourcePos(a)
  if a.coords then return a.coords end
  if a.player then
    local ped = lsmp.getPlayerPed(a.player)
    if ped and ped ~= 0 then return getEntityCoords(ped, true) end
    return nil
  end
  if a.entity then
    local h = handleOf(a.entity)
    if h then return getEntityCoords(h, true) end
  end
  return nil
end

local function volumeOf(a)
  if not (a.coords or a.entity or a.player) then return a.base end
  local p = sourcePos(a)
  if not p then return 0.0 end
  local d = Util.distance(getEntityCoords(playerPedId(), true), p)
  local near = a.range * 0.15
  if d <= near then return a.base end
  if d >= a.range then return 0.0 end
  local f = math.max(0.0, 1.0 - (d - near) / (a.range - near))
  local v = a.base * f * f
  -- Below 2 %: silence (a faint sound must not stay across the map).
  return v < 0.02 and 0.0 or v
end

lsmp.onServer("rlx:audio", function(a)
  if type(a) ~= "table" or a.id == nil then return end
  local id = tostring(a.id)
  if a.stop then
    audios[id] = nil
    lsmp.emit("rlx:ui:audio", { id = id, stop = true })
    return
  end
  if a.update then
    local e = audios[id]
    if e then e.base = tonumber(a.volume) or e.base; e.last = -1 end
    if e and not (e.coords or e.entity or e.player) then lsmp.emit("rlx:ui:audio", { id = id, volume = e.base, update = true }) end
    return
  end
  local e = { base = tonumber(a.volume) or 0.6, coords = Util.vec(a.coords) or nil, entity = a.entity or nil, player = a.player or nil,
    range = tonumber(a.range) or 20.0, last = -1 }
  audios[id] = e
  local v = volumeOf(e)
  e.last = v
  lsmp.emit("rlx:ui:audio", { id = id, src = a.src, volume = v, loop = a.loop == true })
end)
lsmp.on("rlx:audioEnded", function(id) audios[tostring(id)] = nil end)

lsmp.createThread(function()
  while true do
    lsmp.wait(100)
    for id, e in pairs(audios) do
      if e.coords or e.entity or e.player then
        local v = volumeOf(e)
        -- Each change of 1.5 %, and always the step to silence or out of it.
        if math.abs(v - e.last) > 0.015 or ((v == 0) ~= (e.last == 0)) then
          e.last = v
          lsmp.emit("rlx:ui:audio", { id = id, volume = v, update = true })
        end
      end
    end
  end
end)

lsmp.on("rlx:playerLogout", function()
  for id in pairs(audios) do lsmp.emit("rlx:ui:audio", { id = id, stop = true }) end
  audios = {}
end)

lsmp.onServer("rlx:timer", function(t) if type(t) == "table" then lsmp.emit("rlx:ui:timer", t) end end)
lsmp.onServer("rlx:waypoint", function(c) if type(c) == "table" then nat("setNewWaypoint", c.x + 0.0, c.y + 0.0) end end)
