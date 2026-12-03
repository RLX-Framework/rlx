-- RLX (client): death state and respawn (death module).
--
-- When the player dies, the core emits the local event "rlx:dead"
-- (respawnSeconds); when alive again, "rlx:alive". The screen (rlx_death or
-- yours) announces itself with RLX.RegisterProvider("death") and calls
-- RLX.Respawn() when the player asks for it.
-- Without a death screen, the player respawns at the hospital by themselves after the delay.

if lsmp.gameType() ~= "MP" then return end

Death = { at = nil, busy = false, delay = nil }

local function alive()
  if not Client.dead and not Death.at then return end
  Client.dead = false
  Death.at, Death.delay = nil, nil
  lsmp.emit("rlx:alive")
end

-- The server changes the delay of this death (RLX.SetRespawnDelay, an
-- ambulance resource): the screen counts again from what is left.
lsmp.onServer("rlx:deathDelay", function(seconds)
  seconds = tonumber(seconds)
  if not seconds or not Client.dead or not Modules.on("death") then return end
  local elapsed = Death.at and (lsmp.getTickCount() - Death.at) / 1000 or 0
  Death.delay = elapsed + seconds
  lsmp.emit("rlx:dead", math.ceil(seconds))
end)

-- lsmp.resurrect clears the area where the player comes back: NPCs, cars and
-- objects around vanished on a /revive. So the player is brought back high in
-- the sky above the spot (nothing there to clear), then put down where they
-- must be, frozen until the ground is loaded. The server then puts back at
-- once the RLX NPCs and props near them (rlx:resurrected).
-- Config.Death.reviveAbove = false: the plain lsmp.resurrect.
local function bringBack(p, heading, feet)
  heading = (heading or 0.0) + 0.0
  if Config.Death.reviveAbove == false then
    lsmp.resurrect({ x = p.x, y = p.y, z = p.z }, { heading = heading })
    pcall(lsmp.emitServer, "rlx:resurrected")
    return
  end
  if not lsmp.resurrect({ x = p.x, y = p.y, z = 1500.0 }, { heading = heading }) then
    lsmp.resurrect({ x = p.x, y = p.y, z = p.z }, { heading = heading })
    pcall(lsmp.emitServer, "rlx:resurrected")
    return
  end
  local ped = playerPedId()
  requestCollisionAtCoord(p.x, p.y, p.z)
  local function away(c) return c.z > p.z + 30.0 or math.abs(c.x - p.x) + math.abs(c.y - p.y) > 6.0 end
  local function putDown()
    setEntityCoordsNoOffset(ped, p.x + 0.0, p.y + 0.0, p.z + (feet and 1.0 or 0.0), false, false, false)
    setEntityHeading(ped, heading)
  end
  -- Put down at once, then again while the resurrection may still move it,
  -- until it has stayed in place for 20 frames (1.5 s at most).
  local untilAt, still = lsmp.getTickCount() + 1500, 0
  repeat
    ped = playerPedId()
    freezeEntityPosition(ped, true)
    if away(getEntityCoords(ped, true)) then putDown(); still = 0 else still = still + 1 end
    lsmp.wait(0)
  until still >= 20 or lsmp.getTickCount() > untilAt
  local waitGround = lsmp.getTickCount() + 3000
  while not hasCollisionLoadedAroundEntity(ped) and lsmp.getTickCount() < waitGround do
    requestCollisionAtCoord(p.x, p.y, p.z)
    lsmp.wait(50)
  end
  freezeEntityPosition(ped, false)
  pcall(lsmp.emitServer, "rlx:resurrected")
  -- Never left up there by a late move: a fall from 1500 m would kill.
  lsmp.createThread(function()
    for _ = 1, 20 do
      lsmp.wait(100)
      ped = playerPedId()
      if getEntityCoords(ped, true).z > p.z + 100.0 then putDown() end
    end
  end)
end

-- Respawn at the hospital (the server checks the delay).
function Death.respawn()
  if not Client.dead or Death.busy then return false end
  Death.busy = true
  local res = lsmp.callServer("rlx:respawn")
  if res and res.ok and res.data then
    local p = res.data
    doScreenFadeOut(400)
    lsmp.wait(450)
    bringBack(p, p.heading, true)
    alive()
    lsmp.wait(500)
    doScreenFadeIn(600)
    Death.busy = false
    return true
  end
  Death.busy = false
  return false, res and res.err
end

lsmp.on("playerDeath", function(pid)
  if pid ~= Client.me or not Client.data then return end
  Client.dead = true
  if not Modules.on("death") then return end
  Death.at = lsmp.getTickCount()
  Death.delay = Config.Death.respawnSeconds
  lsmp.emit("rlx:dead", Config.Death.respawnSeconds)
  -- No death screen: automatic respawn after the delay (it may change).
  if not Client.provider("death") then
    local at = Death.at
    while Client.dead and Death.at == at and lsmp.getTickCount() - at < (Death.delay or 0) * 1000 + 200 do lsmp.wait(250) end
    if Client.dead and Death.at == at and not Client.provider("death") then Death.respawn() end
  end
end)

-- Revived on the spot (/revive, ambulance resource...).
lsmp.onServer("rlx:revive", function()
  local ped = playerPedId()
  local c = getEntityCoords(ped, true)
  local fade = Config.Death.reviveAbove ~= false
  if fade then doScreenFadeOut(150); lsmp.wait(160) end
  bringBack({ x = c.x, y = c.y, z = c.z }, getEntityHeading(ped))
  alive()
  if fade then doScreenFadeIn(300) end
  Client.notify(L("revived"), "success")
end)

-- Brought back by another resource without going through the framework.
lsmp.createThread(function()
  while true do
    lsmp.wait(1000)
    if Client.dead and not Death.busy then
      local since = Death.at and (lsmp.getTickCount() - Death.at) or 3000
      if since > 2000 and not isEntityDead(playerPedId()) then alive() end
    end
  end
end)

lsmp.on("rlx:playerLogout", function() Death.at, Death.delay = nil, nil; Client.dead = false end)
