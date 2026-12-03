-- RLX (server): things seen and heard by players, decided by the server.
--
--   RLX.AttachObject(source, { model = "prop_cs_cardbox_01", bone = 28422,
--     offset = { x, y, z }, rotation = { x, y, z } })      -> id (seen by everyone)
--   RLX.DetachObject(id)          RLX.GetAttachedObjects(source)
--   RLX.PlayEffect({ coords, asset = "core", name = "exp_grd_grenade_smoke", scale = 1.0,
--     duration = 4000, range = 120, entity = netId })   -- particles, for the players near
--   RLX.PlaySoundAt({ coords, name = "Bed", set = "WastedSounds", range = 40 })
--   RLX.PlaySoundFor(source | -1, name, set)              -- a sound of the interface
--   RLX.ShowBigMessage(source | -1, { title = "WASTED", text = "...", duration = 4000 })
--   RLX.ShowTimer(source | -1, { id = "heist", label = "Vault", seconds = 90 })  RLX.HideTimer(source | -1, id)
--   RLX.SetWaypoint(source, coords)                       -- the GPS point of the player

Fx = { attached = {}, auto = 0 }

local function targets(who)
  if who == -1 or who == nil then
    local out = {}
    for src in pairs(Players) do out[#out + 1] = src end
    return out
  end
  if type(who) == "table" then return who end
  local id = Util.toInt(who)
  return id and lsmp.playerExists(id) and { id } or {}
end

-- The players within `range` of a position (all players without a position).
local function near(coords, range)
  local c = Util.vec(coords)
  local out = {}
  for src in pairs(Players) do
    local ped = lsmp.getPlayerPed(src)
    local p = ped and lsmp.getEntityCoords(ped)
    if not c or (p and Util.distance(p, c) <= range) then out[#out + 1] = src end
  end
  return out
end

---------------------------------------------------------------------------
-- Objects held or carried by a player
---------------------------------------------------------------------------

local function call(name, ...)
  local f = Util.api(name)
  if not f then return false end
  local ok, r = pcall(f, ...)
  return ok and r
end

-- No network entity: attaching a networked object to a ped crashed the game
-- (null read). The list is player meta "rlx:held" (1..n), and every client
-- creates its own local object and attaches it to the holder's ped
-- (client/fx.lua). Nothing to stream, nothing to sync, gone with the player.
local function publish(src)
  local list = {}
  for _, a in pairs(Fx.attached) do
    if a.source == src then
      list[#list + 1] = { id = a.id, model = a.model, bone = a.bone, offset = a.offset, rot = a.rot, n = a.n }
    end
  end
  table.sort(list, function(x, y) return x.n < y.n end)
  pcall(lsmp.setPlayerMeta, src, "rlx:held", #list > 0 and list or nil)
end

function Fx.attach(src, def, owner)
  src = Util.toInt(src)
  if not src or not lsmp.playerExists(src) or type(def) ~= "table" then return nil, "player and definition expected" end
  local m = def.model
  if type(m) ~= "string" or m == "" or #m > 64 then return nil, "model expected" end
  Fx.auto = Fx.auto + 1
  local id = def.id ~= nil and tostring(def.id) or ("attach" .. Fx.auto)
  local old = Fx.attached[id]
  if old then Fx.attached[id] = nil; if old.source ~= src then publish(old.source) end end
  local count = 0
  for _, a in pairs(Fx.attached) do if a.source == src then count = count + 1 end end
  if count >= 8 then return nil, "too many objects held (8)" end
  Fx.attached[id] = { id = id, owner = owner, source = src, model = m, n = Fx.auto,
    bone = Util.toInt(def.bone) or 28422, offset = Util.vec(def.offset) or { x = 0.0, y = 0.0, z = 0.0 },
    rot = Util.vec(def.rotation) or { x = 0.0, y = 0.0, z = 0.0 } }
  publish(src)
  return id
end

function Fx.detach(id)
  local a = Fx.attached[tostring(id)]
  if not a then return false end
  Fx.attached[a.id] = nil
  if lsmp.playerExists(a.source) then publish(a.source) end
  return true
end

function Fx.detachAll(src)
  local any = false
  for id, a in pairs(Fx.attached) do if a.source == src then Fx.attached[id] = nil; any = true end end
  if any and lsmp.playerExists(src) then publish(src) end
  return any
end

function Fx.attachedTo(src)
  local out = {}
  for _, a in pairs(Fx.attached) do if a.source == src then out[#out + 1] = { id = a.id, model = a.model, bone = a.bone } end end
  table.sort(out, function(x, y) return x.id < y.id end)
  return out
end

-- The props of a progress bar (client/ui.lua): held while it runs, for
-- everyone to see. Two at most, gone when the bar ends (or after 2 minutes).
local progressProps = {}
local function dropProgressProps(src)
  local ids = progressProps[src]
  progressProps[src] = nil
  for _, id in ipairs(ids or {}) do Fx.detach(id) end
end
lsmp.onCall("rlx:progressProps", function(source, list)
  if source == nil or not Players[source] or type(list) ~= "table" then return false end
  dropProgressProps(source)
  local ids = {}
  for i = 1, math.min(#list, 2) do
    local p = list[i]
    if type(p) == "table" then
      local id = Fx.attach(source, { id = "progress:" .. source .. ":" .. i, model = p.model, bone = p.bone,
        offset = p.offset or nil, rotation = p.rotation or nil }, "rlx")
      if id then ids[#ids + 1] = id end
    end
  end
  if #ids == 0 then return false end
  progressProps[source] = ids
  setTimeout(function() if progressProps[source] == ids then dropProgressProps(source) end end, 120000)
  return true
end)
lsmp.onClient("rlx:progressPropsDone", function(source) dropProgressProps(source) end)

lsmp.on("playerLeave", function(src) progressProps[src] = nil; for id, a in pairs(Fx.attached) do if a.source == src then Fx.attached[id] = nil end end end)
lsmp.on("rlx:playerUnloading", function(src) Fx.detachAll(src) end)
lsmp.on("resourceStop", function(name)
  for id, a in pairs(Fx.attached) do if a.owner == name or name == "rlx" then Fx.detach(id) end end
end)

---------------------------------------------------------------------------
-- Effects, sounds, messages, timers, waypoint
---------------------------------------------------------------------------

function Fx.effect(def)
  if type(def) ~= "table" or type(def.name) ~= "string" then return false, "effect name expected" end
  local c = Util.vec(def.coords)
  if not c and not Util.toInt(def.entity) then return false, "coords or entity expected" end
  local e = { coords = c, entity = Util.toInt(def.entity), asset = type(def.asset) == "string" and def.asset or "core", name = def.name,
    scale = Util.clamp(Util.toNumber(def.scale) or 1.0, 0.05, 20.0), duration = Util.toInt(def.duration),
    offset = Util.vec(def.offset), color = type(def.color) == "table" and def.color or nil }
  local range = Util.clamp(Util.toNumber(def.range) or 120.0, 5.0, 1000.0)
  local list = e.entity and targets(-1) or near(c, range)
  for _, src in ipairs(list) do lsmp.emitClient(src, "rlx:fx", e) end
  return true, #list
end

function Fx.soundAt(def)
  if type(def) ~= "table" or type(def.name) ~= "string" then return false end
  local c = Util.vec(def.coords)
  if not c then return false end
  local range = Util.clamp(Util.toNumber(def.range) or 40.0, 1.0, 500.0)
  local list = near(c, range)
  for _, src in ipairs(list) do lsmp.emitClient(src, "rlx:sound", { coords = c, name = def.name, set = def.set, range = range }) end
  return true, #list
end

function Fx.soundFor(who, name, set)
  if type(name) ~= "string" then return false end
  for _, src in ipairs(targets(who)) do lsmp.emitClient(src, "rlx:sound", { name = name, set = set }) end
  return true
end

function Fx.bigMessage(who, def)
  if type(def) ~= "table" then def = { title = tostring(def or "") } end
  local m = { title = tostring(def.title or ""):sub(1, 80), text = def.text and tostring(def.text):sub(1, 160) or "",
    duration = Util.clamp(Util.toInt(def.duration) or 4000, 500, 20000), style = def.style == "mid" and "mid" or "big" }
  for _, src in ipairs(targets(who)) do lsmp.emitClient(src, "rlx:bigMessage", m) end
  return true
end

function Fx.timer(who, def)
  if type(def) ~= "table" then return false end
  local t = { id = tostring(def.id or "timer"), label = tostring(def.label or ""):sub(1, 60), seconds = Util.clamp(Util.toInt(def.seconds) or 60, 1, 86400),
    color = type(def.color) == "string" and def.color or nil }
  for _, src in ipairs(targets(who)) do lsmp.emitClient(src, "rlx:timer", t) end
  return true
end

function Fx.hideTimer(who, id)
  for _, src in ipairs(targets(who)) do lsmp.emitClient(src, "rlx:timer", { id = tostring(id or "timer"), hide = true }) end
  return true
end

-- Your own sounds and music (like interact-sound / xsound), played by the
-- interface page: a file of rlx_ui/web/sounds ("alarm.ogg") or an https:// URL.
-- Positional with coords, a netId (entity) or a player (follows them): the
-- volume falls with the distance up to `range`; heard by everyone near.
--   local id = RLX.PlayAudio(-1 | source | { sources }, { sound = "chime.wav" | url = "https://...",
--     volume = 0.6, loop = false, coords = c | entity = netId | player = source, range = 20 })
--   RLX.StopAudio(id)   RLX.SetAudioVolume(id, 0.3)
Fx.audios, Fx.audioAuto = {}, 0
local function audioDef(def)
  local src
  if type(def.url) == "string" and def.url:match("^https://") then src = def.url:sub(1, 400)
  elseif type(def.sound) == "string" and def.sound:match("^[%w_%-%./]+$") and not def.sound:find("..", 1, true) then
    src = "sounds/" .. (def.sound:find("%.%w+$") and def.sound or (def.sound .. ".ogg"))
  end
  return src
end
function Fx.playAudio(who, def, owner)
  if type(def) ~= "table" then return nil, "definition expected" end
  local src = audioDef(def)
  if not src then return nil, "sound (file of rlx_ui/web/sounds) or url (https://) expected" end
  Fx.audioAuto = Fx.audioAuto + 1
  local id = def.id ~= nil and tostring(def.id) or ("audio" .. Fx.audioAuto)
  local a = { id = id, owner = owner, src = src, volume = Util.clamp(Util.toNumber(def.volume) or 0.6, 0.0, 1.0), loop = def.loop == true,
    coords = Util.vec(def.coords) or false, entity = Util.toInt(def.entity) or false, player = Util.toInt(def.player) or false,
    range = Util.clamp(Util.toNumber(def.range) or 20.0, 1.0, 500.0) }
  local positional = a.coords or a.entity or a.player
  local list
  if who == nil or who == -1 then
    -- Everyone (positional: those near the sound, and for a loop, everyone: their game fades it by distance).
    if positional and not a.loop and a.coords then list = near(a.coords, a.range + 10.0) else list = targets(-1) end
  else
    list = targets(who)
  end
  a.targets = (who ~= nil and who ~= -1) and list or nil
  if a.loop then Fx.audios[id] = a end
  for _, s in ipairs(list) do lsmp.emitClient(s, "rlx:audio", a) end
  return id
end
function Fx.stopAudio(id)
  id = tostring(id)
  local a = Fx.audios[id]
  Fx.audios[id] = nil
  for _, s in ipairs(a and a.targets or targets(-1)) do lsmp.emitClient(s, "rlx:audio", { id = id, stop = true }) end
  return true
end
function Fx.setAudioVolume(id, v)
  id = tostring(id)
  local a = Fx.audios[id]
  v = Util.clamp(Util.toNumber(v) or 0.5, 0.0, 1.0)
  if a then a.volume = v end
  for _, s in ipairs(a and a.targets or targets(-1)) do lsmp.emitClient(s, "rlx:audio", { id = id, volume = v, update = true }) end
  return true
end
-- A player arriving hears the loops already playing for everyone.
lsmp.on("rlx:playerLoaded", function(src)
  for _, a in pairs(Fx.audios) do if not a.targets then lsmp.emitClient(src, "rlx:audio", a) end end
end)
lsmp.on("resourceStop", function(name)
  for id, a in pairs(Fx.audios) do if a.owner == name then Fx.stopAudio(id) end end
end)

-- GTA's countdown (3, 2, 1, GO) for one player, a list or everyone (-1).
-- Does not wait: lsmp.wait(seconds * 1000) to start something on "GO".
function Fx.countdown(who, def)
  if type(def) ~= "table" then def = { seconds = def } end
  local c = { seconds = Util.clamp(Util.toInt(def.seconds) or 3, 1, 10), text = def.text and tostring(def.text):sub(1, 20) or "GO" }
  for _, src in ipairs(targets(who)) do lsmp.emitClient(src, "rlx:countdown", c) end
  return true
end

function Fx.waypoint(src, coords)
  local c = Util.vec(coords)
  src = Util.toInt(src)
  if not c or not src then return false end
  lsmp.emitClient(src, "rlx:waypoint", c)
  return true
end
