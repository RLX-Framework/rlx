-- RLX (client): spectating (server/spectate.lua). A camera turns around the
-- watched player, live: mouse to turn, wheel to come closer or move away,
-- Backspace to stop. The spectator's own character waits out of sight.

if lsmp.gameType() ~= "MP" then return end

Spectate = { target = nil, cam = nil, yaw = 0.0, pitch = -12.0, dist = 5.0 }

-- Game natives by name, looked up once (missing in a build: nil).
local callCache = {}
local function call(name, ...)
  local f = callCache[name]
  if f == nil then
    local okF, g = pcall(function() return _ENV[name] end)
    f = okF and type(g) == "function" and g or false
    callCache[name] = f
  end
  if not f then return nil end
  local ok, r = pcall(f, ...)
  if ok then return r end
end

local function stopCam()
  local s = Spectate
  if s.cam then
    call("renderScriptCams", false, false, 0, true, true)
    call("destroyCam", s.cam, false)
    s.cam = nil
  end
  call("clearFocus")
  call("setEntityVisible", playerPedId(), true, false)
  Client.showKeyHints(nil)
end

lsmp.onServer("rlx:spectate", function(target)
  local s = Spectate
  s.target = math.tointeger(target)
  if not s.target then stopCam(); lsmp.emit("rlx:spectating", nil); return end
  if not s.cam then
    local p = getEntityCoords(playerPedId(), true)
    s.cam = call("createCamWithParams", "DEFAULT_SCRIPTED_CAMERA", p.x, p.y, p.z + 2.0, 0.0, 0.0, 0.0, 55.0, true, 2)
    call("setCamActive", s.cam, true)
    call("renderScriptCams", true, false, 0, true, true)
  end
  call("setEntityVisible", playerPedId(), false, false)
  Client.showKeyHints({
    { keys = { "mouse" }, label = L("spectate_turn") },
    { keys = { "wheel" }, label = L("spectate_zoom") },
    { keys = { 194 }, label = L("spectate_stop") },
  })
  lsmp.emit("rlx:spectating", s.target)
end)

lsmp.onTick(function()
  local s = Spectate
  if not s.target or not s.cam then return end
  call("disableAllControlActions", 0)
  s.yaw = s.yaw - (call("getDisabledControlNormal", 0, 1) or 0.0) * 8.0
  s.pitch = math.max(-70.0, math.min(30.0, s.pitch - (call("getDisabledControlNormal", 0, 2) or 0.0) * 6.0))
  if call("isDisabledControlJustPressed", 0, 241) then s.dist = math.max(1.5, s.dist - 0.75) end
  if call("isDisabledControlJustPressed", 0, 242) then s.dist = math.min(25.0, s.dist + 0.75) end
  if call("isDisabledControlJustPressed", 0, 194) or call("isDisabledControlJustPressed", 0, 202) then
    lsmp.emitServer("rlx:spectateStop")
    return
  end
  local ped = lsmp.getPlayerPed(s.target)
  if not ped or ped == 0 then return end
  local p = getEntityCoords(ped, true)
  local yaw, pitch = math.rad(s.yaw), math.rad(s.pitch)
  local cx = p.x - math.sin(yaw) * math.cos(pitch) * s.dist
  local cy = p.y + math.cos(yaw) * math.cos(pitch) * s.dist
  local cz = p.z + 0.6 - math.sin(pitch) * s.dist
  call("setCamCoord", s.cam, cx, cy, cz)
  call("pointCamAtCoord", s.cam, p.x, p.y, p.z + 0.5)
  call("setFocusPosAndVel", p.x, p.y, p.z, 0.0, 0.0, 0.0)
end)

lsmp.on("rlx:playerLogout", function() Spectate.target = nil; stopCam() end)
