-- RLX (client): routes of checkpoints (server/routes.lua), GTA's countdown,
-- scripted camera paths (RLX.PlayCamera) and the camera on an NPC during a
-- dialog (RLX.OpenDialog).

if lsmp.gameType() ~= "MP" then return end

Cinema = {}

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

local function sound(name, set) nat("playSoundFrontend", -1, name, set or "HUD_MINI_GAME_SOUNDSET", true) end

---------------------------------------------------------------------------
-- Routes: the checkpoint to reach (GTA checkpoint, arrow to the next one),
-- its blip and GPS line. The server says when it is passed.
---------------------------------------------------------------------------

-- GTA checkpoint types: [kind] = { normal, last }.
local TYPES = { ground = { 0, 4 }, water = { 0, 4 }, flag = { 4, 4 }, air = { 10, 14 }, ring = { 40, 14 } }
local route = nil -- { def, cp }

local function clearRoute()
  if route and route.cp then nat("deleteCheckpoint", route.cp) end
  if Points and Points.removeBlip then Points.removeBlip("rlx:route") end
  lsmp.emit("rlx:ui:timer", { id = "rlx_route", hide = true })
  route = nil
end

lsmp.onServer("rlx:route", function(r)
  local had = route ~= nil
  local prevIndex = route and route.def.index
  if route and route.cp then nat("deleteCheckpoint", route.cp); route.cp = nil end
  if type(r) ~= "table" then
    if had then clearRoute() end
    return
  end
  if had and prevIndex ~= r.index then sound("CHECKPOINT_NORMAL") end
  route = { def = r }
  local p, n = r.point, r.nextPoint
  local t = TYPES[r.kind] or TYPES.ground
  local kind = r.last and t[2] or t[1]
  local ground = r.kind ~= "air" and r.kind ~= "ring"
  local z = p.z + (ground and -1.0 or 0.0)
  local to = type(n) == "table" and n or p
  local c = r.color or { r = 240, g = 200, b = 80 }
  route.cp = nat("createCheckpoint", kind, p.x + 0.0, p.y + 0.0, z, to.x + 0.0, to.y + 0.0, to.z + 0.0, (r.radius or 6.0) + 0.0, c.r or 240, c.g or 200, c.b or 80, 160, 0)
  if route.cp and ground then nat("setCheckpointCylinderHeight", route.cp, 4.0, 4.0, (r.radius or 6.0) + 0.0) end
  if r.blip and Points and Points.setBlip then
    Points.setBlip({ id = "rlx:route", coords = { x = p.x, y = p.y, z = p.z }, sprite = r.last and 38 or 1, color = 5, scale = 0.9,
      label = r.last and "Finish" or ("Checkpoint " .. r.index .. "/" .. r.total), shortRange = false, route = r.gps ~= false, routeColor = 5 })
  end
  local label = (r.laps or 1) > 1 and (r.index .. " / " .. r.total .. "  ·  " .. r.lap .. " / " .. r.laps) or (r.index .. " / " .. r.total)
  if r.timeLeft then
    lsmp.emit("rlx:ui:timer", { id = "rlx_route", label = label, seconds = math.max(1, math.ceil(r.timeLeft / 1000)) })
  end
end)

-- The end of a route: the server sends false (finish sound when it was the last).
lsmp.onServer("rlx:routeDone", function(ok) sound(ok and "CHECKPOINT_PERFECT" or "CHECKPOINT_MISSED") end)
lsmp.on("rlx:playerLogout", function() if route then clearRoute() end end)

---------------------------------------------------------------------------
-- GTA's countdown (3, 2, 1, GO), drawn by the game's scaleform.
---------------------------------------------------------------------------

local countdown = nil
function Cinema.countdown(def)
  def = type(def) == "table" and def or { seconds = def }
  local seconds = math.max(1, math.min(10, math.floor(tonumber(def.seconds) or 3)))
  local sf = nat("requestScaleformMovie", "COUNTDOWN")
  for _ = 1, 200 do
    if sf and nat("hasScaleformMovieLoaded", sf) then break end
    lsmp.wait(10)
  end
  local function show(text, r, g, b)
    if sf and nat("hasScaleformMovieLoaded", sf) then
      nat("beginScaleformMovieMethod", sf, "SET_MESSAGE")
      nat("scaleformMovieMethodAddParamTextureNameString", text)
      nat("scaleformMovieMethodAddParamInt", r)
      nat("scaleformMovieMethodAddParamInt", g)
      nat("scaleformMovieMethodAddParamInt", b)
      nat("scaleformMovieMethodAddParamBool", true)
      nat("endScaleformMovieMethod")
      -- Kept a little longer than the 1 s step, so the movie is not
      -- released between two numbers.
      countdown = { sf = sf, untilAt = lsmp.getTickCount() + 1400 }
    else
      Client.notify(text, "info", 900)
    end
  end
  for i = seconds, 1, -1 do
    show(tostring(i), 240, 200, 80)
    sound("3_2_1", "HUD_MINI_GAME_SOUNDSET")
    lsmp.wait(1000)
  end
  show(tostring(def.text or "GO"), 80, 220, 120)
  sound("GO", "HUD_MINI_GAME_SOUNDSET")
  return true
end
lsmp.onServer("rlx:countdown", function(def) Cinema.countdown(def) end)

lsmp.onTick(function()
  if not countdown then return end
  if lsmp.getTickCount() > countdown.untilAt then
    nat("setScaleformMovieAsNoLongerNeeded", countdown.sf)
    countdown = nil
    return
  end
  nat("drawScaleformMovieFullscreen", countdown.sf, 255, 255, 255, 255, 0)
end)

---------------------------------------------------------------------------
-- Scripted cameras
---------------------------------------------------------------------------

local playing = nil -- { cams, skip }

-- Cinema mode: GTA's HUD and radar, and every RLX page kept by RLX.KeepPage
-- (HUD, chat, notifications...), hidden while a film plays.
Cinema.mode = false
local function pagesHidden() return Cinema.mode or (playing ~= nil and playing.hideHud) end
local lastHidden = false
local function syncPages()
  local h = pagesHidden() and true or false
  if h == lastHidden then return end
  lastHidden = h
  -- Sent by the next frame (below): sent from inside a call of another
  -- resource (the bridge), the event did not always reach the pages.
  Cinema.pendingPages = h
end
function Cinema.setMode(on)
  Cinema.mode = on == true
  syncPages()
  return true
end

local function camAt(p)
  local c = Util.vec(p.coords) or Util.vec(p)
  if not c then return nil end
  local rot = Util.vec(p.rotation) or { x = 0.0, y = 0.0, z = 0.0 }
  local cam = nat("createCamWithParams", "DEFAULT_SCRIPTED_CAMERA", c.x + 0.0, c.y + 0.0, c.z + 0.0, rot.x + 0.0, rot.y + 0.0, rot.z + 0.0, (tonumber(p.fov) or 50.0) + 0.0, false, 2)
  if not cam then return nil end
  local look = Util.vec(p.lookAt)
  if look then nat("pointCamAtCoord", cam, look.x + 0.0, look.y + 0.0, look.z + 0.0) end
  return cam, c
end

local function release(cams, blendMs)
  nat("renderScriptCams", false, (blendMs or 0) > 0, blendMs or 0, true, true)
  for _, cam in ipairs(cams) do nat("destroyCam", cam, false) end
  nat("clearFocus")
end

-- RLX.PlayCamera({ points = { { coords, lookAt | rotation, fov, duration }, ... },
--   blend = 800 (ms from and back to the game camera), ease = true, skip = true, hideHud = true })
-- -> true at the end, "skipped" if the player skipped it, false if it could not start.
function Cinema.play(def)
  if type(def) ~= "table" or type(def.points) ~= "table" or #def.points == 0 then return false end
  if playing then playing.skip = true; lsmp.wait(50) end
  local run = { cams = {}, skip = false, hideHud = def.hideHud ~= false, canSkip = def.skip ~= false }
  playing = run
  syncPages()
  local blend = math.max(0, math.min(5000, math.floor(tonumber(def.blend) or 800)))
  local ease = def.ease ~= false
  local first, at = camAt(def.points[1])
  if not first then playing = nil; return false end
  run.cams[1] = first
  nat("setFocusPosAndVel", at.x, at.y, at.z, 0.0, 0.0, 0.0)
  nat("setCamActive", first, true)
  nat("renderScriptCams", true, blend > 0, blend, true, true)
  local function hold(ms)
    local untilAt = lsmp.getTickCount() + math.max(0, ms)
    while lsmp.getTickCount() < untilAt do
      if run.skip then return false end
      lsmp.wait(0)
    end
    return true
  end
  local finished = hold(blend + (tonumber(def.points[1].duration) or 3000))
  for i = 2, #def.points do
    if not finished then break end
    local p = def.points[i]
    local cam, c = camAt(p)
    if cam then
      run.cams[#run.cams + 1] = cam
      nat("setFocusPosAndVel", c.x, c.y, c.z, 0.0, 0.0, 0.0)
      local ms = math.max(0, math.floor(tonumber(p.duration) or 3000))
      nat("setCamActiveWithInterp", cam, run.cams[#run.cams - 1], ms, ease and 1 or 0, ease and 1 or 0)
      finished = hold(ms + (tonumber(p.wait) or 0))
    end
  end
  release(run.cams, run.skip and 0 or blend)
  if playing == run then playing = nil end
  syncPages()
  return finished and true or "skipped"
end

function Cinema.stop() if playing then playing.skip = true; return true end return false end

lsmp.onTick(function()
  if Cinema.pendingPages ~= nil then
    local h = Cinema.pendingPages
    Cinema.pendingPages = nil
    lsmp.emit("rlx:cinema", h)
  end
  if Cinema.mode then nat("hideHudAndRadarThisFrame") end
  local run = playing
  if not run then return end
  if run.hideHud then nat("hideHudAndRadarThisFrame") end
  if run.canSkip then
    nat("disableControlAction", 0, 194, true)
    nat("disableControlAction", 0, 202, true)
    if nat("isDisabledControlJustPressed", 0, 194) or nat("isDisabledControlJustPressed", 0, 202) then run.skip = true end
  end
end)

---------------------------------------------------------------------------
-- The camera on someone you talk to (RLX.OpenDialog with an NPC)
---------------------------------------------------------------------------

-- A camera in front of the entity's face, a little to the side, the player's
-- character turned towards it. Returns a handle for Cinema.unfocus.
local focused = {} -- cameras of dialogs still alive
function Cinema.focus(entity)
  if not entity or entity == 0 or not nat("doesEntityExist", entity) then return nil end
  local base = getEntityCoords(entity, true)
  local head = Util.vec(nat("getPedBoneCoords", entity, 31086, 0.0, 0.0, 0.0))
  if not head or head.z == 0 then head = { x = base.x, y = base.y, z = base.z + 0.65 } end
  local hd = math.rad(nat("getEntityHeading", entity) or 0.0)
  local fx, fy = -math.sin(hd), math.cos(hd)
  local rx, ry = fy, -fx
  local cx, cy, cz = head.x + fx * 1.35 + rx * 0.45, head.y + fy * 1.35 + ry * 0.45, head.z + 0.05
  local cam = nat("createCamWithParams", "DEFAULT_SCRIPTED_CAMERA", cx, cy, cz, 0.0, 0.0, 0.0, 38.0, false, 2)
  if not cam then return nil end
  nat("pointCamAtCoord", cam, head.x + 0.0, head.y + 0.0, head.z - 0.02)
  nat("setCamActive", cam, true)
  nat("renderScriptCams", true, true, 600, true, true)
  local me = playerPedId()
  nat("taskTurnPedToFaceEntity", me, entity, 1500)
  nat("taskLookAtEntity", entity, me, 8000, 2048, 3)
  focused[cam] = true
  return { cam = cam }
end

-- Back to the game camera. The camera is destroyed only once the blend back is
-- over: destroying it during the blend left the game stuck on it.
function Cinema.unfocus(h)
  if type(h) ~= "table" or not h.cam or h.done then return end
  h.done = true
  nat("renderScriptCams", false, true, 500, true, true)
  lsmp.createThread(function()
    lsmp.wait(600)
    nat("destroyCam", h.cam, false)
    focused[h.cam] = nil
    -- Nothing else drives the camera (no camera path started meanwhile):
    -- make sure the game has it back.
    if not playing and not next(focused) then nat("renderScriptCams", false, false, 0, true, true) end
  end)
end

-- Anything left on screen (a script stopped in the middle): the game camera back.
function Cinema.reset()
  for cam in pairs(focused) do nat("destroyCam", cam, false) end
  focused = {}
  if playing then release(playing.cams, 0); playing = nil end
  nat("renderScriptCams", false, false, 0, true, true)
  nat("clearFocus")
  syncPages()
end

lsmp.on("rlx:playerLogout", function() Cinema.reset() end)
lsmp.on("rlx:dead", function() if next(focused) or playing then Cinema.reset() end end)
lsmp.on("resourceStop", function(name)
  if name ~= "rlx" then return end
  if route then clearRoute() end
  Cinema.mode = false
  Cinema.reset()
  -- No next frame for rlx: the pages are shown again now.
  Cinema.pendingPages = nil
  lsmp.emit("rlx:cinema", false)
end)
