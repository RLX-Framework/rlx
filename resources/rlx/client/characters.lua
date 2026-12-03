-- RLX (client): arrival on the server, character choice, spawn.
--
-- The session (list of characters) goes to the identity screen through
-- the local event "rlx:characterSelection" (session). That screen (rlx_identity
-- or yours) announces itself with RLX.RegisterProvider("characters") and calls
-- RLX.SelectCharacter / RLX.CreateCharacter / RLX.DeleteCharacter.
-- Without an identity screen, the core picks the first character, or creates
-- a default one: the player is never stuck.

if lsmp.gameType() ~= "MP" then return end

Characters = { session = nil }

local function call(name, ...)
  local res, err = lsmp.callServer({ name = name, timeoutMs = 30000 }, ...)
  if not res then return { ok = false, err = err } end
  return res
end

-- Default look of a "freemode" ped (without an appearance resource).
local function defaultLook(ped, sex)
  setPedDefaultComponentVariation(ped)
  if sex == "f" then
    setPedHeadBlendData(ped, 21, 0, 0, 21, 0, 0, 0.0, 0.0, 0.0, false)
  else
    setPedHeadBlendData(ped, 0, 0, 0, 0, 0, 0, 0.0, 0.0, 0.0, false)
  end
end

-- The server loaded the character: spawn it.
function Characters.spawn(res)
  Client.data = res.player
  Client.shared = res.shared
  Client.dead = false

  local spawned = false
  local off = lsmp.on("playerSpawn", function(pid)
    if pid == Client.me then spawned = true end
  end)
  lsmp.spawn({ x = res.spawn.x, y = res.spawn.y, z = res.spawn.z }, { heading = res.spawn.heading, model = res.model })
  local t = 0
  while not spawned and t < 30000 do
    lsmp.wait(100)
    t = t + 100
  end
  off()

  local ped = playerPedId()
  if Client.provider("skin") then
    lsmp.emit("rlx:applySkin", res.skin, res.player.sex)
  else
    defaultLook(ped, res.player.sex)
  end
  -- After /logout, the ped was hidden and frozen: give it back (the model may
  -- have changed with the appearance, hence playerPedId() again).
  for _ = 1, 3 do
    ped = playerPedId()
    setEntityVisible(ped, true, false)
    freezeEntityPosition(ped, false)
    pcall(function() resetEntityAlpha(ped) end)
    lsmp.wait(300)
  end

  lsmp.emitServer("rlx:spawned")
  lsmp.emit("rlx:playerLoaded", Client.data)
  Commands.refresh()

  if res.dead then
    lsmp.wait(500)
    setEntityHealth(playerPedId(), 0, 0)
  end
end

function Characters.select(id)
  local res = call("rlx:selectCharacter", id)
  if res.ok then
    lsmp.emit("rlx:characterSelected", id)
    lsmp.createThread(function() Characters.spawn(res.data) end)
    return { ok = true }
  end
  return { ok = false, err = res.err }
end

function Characters.create(input)
  local res = call("rlx:createCharacter", input)
  if res.ok and Characters.session then
    Characters.session.chars[#Characters.session.chars + 1] = res.data
  end
  return res
end

function Characters.delete(id)
  local res = call("rlx:deleteCharacter", id)
  if res.ok and Characters.session then
    for i, c in ipairs(Characters.session.chars) do
      if c.id == id then table.remove(Characters.session.chars, i); break end
    end
  end
  return res
end

-- Without an identity screen: first character, or a new default one.
function Characters.fallback(session)
  lsmp.warn("[RLX] no identity resource (rlx_identity): character chosen automatically")
  local first = session.chars[1]
  if not first then
    local made = Characters.create({ firstname = "Nouveau", lastname = "Citoyen", dob = "1990-01-01", sex = "m", height = 175 })
    if not made.ok then
      lsmp.error("[RLX] automatic creation failed: " .. tostring(made.err))
      return
    end
    first = made.data
  end
  Characters.select(first.id)
end

-- Shows the session: on the identity screen if there is one.
function Characters.show(session)
  Characters.session = session
  -- Gives the facade resources time to announce themselves (start).
  local t = 0
  while not Client.provider("characters") and t < 3000 do
    lsmp.wait(100)
    t = t + 100
  end
  if Client.provider("characters") then
    lsmp.emit("rlx:characterSelection", session)
  else
    Characters.fallback(session)
  end
end

-- Back to the selection screen (/logout).
lsmp.onServer("rlx:logout", function(session)
  Client.data = nil
  Client.dead = false
  Client.showTextUI(nil)
  lsmp.emit("rlx:playerLogout")
  local ped = playerPedId()
  freezeEntityPosition(ped, true)
  setEntityVisible(ped, false, false)
  if session then Characters.show(session) end
end)

-- Hot reload of rlx: the character goes on, without respawning
-- (the ped, its position and its clothes did not move).
function Characters.resumed(data)
  if type(data) ~= "table" or type(data.player) ~= "table" then return false end
  local was = Client.data ~= nil
  Client.data = data.player
  Client.shared = data.shared
  Characters.session = nil
  if not was then
    lsmp.closeLoadingScreen()
    local ped = playerPedId()
    setEntityVisible(ped, true, false)
    freezeEntityPosition(ped, false)
    lsmp.emit("rlx:playerLoaded", Client.data)
  end
  lsmp.emit("rlx:playerResumed", Client.data)
  Commands.refresh()
  return true
end

lsmp.onServer("rlx:resumed", function(data) Characters.resumed(data) end)

-- Client part reloaded while the character is in game? The server may
-- restart at the same time: retry for a few seconds.
local function tryResume()
  for _ = 1, 5 do
    local res, err = lsmp.callServer({ name = "rlx:resume", timeoutMs = 20000 })
    if type(res) == "table" then
      if res.ok then return Characters.resumed(res.data) end
      return false
    end
    if err ~= "no-handler" and err ~= "timeout" then return false end
    lsmp.wait(1000)
  end
  return false
end

-- Arrival: ask for the session (the database may take a moment to start).
lsmp.createThread(function()
  if tryResume() then return end
  if Client.data then return end
  local session
  for attempt = 1, 30 do
    local res = call("rlx:session")
    if res.ok then session = res.data; break end
    lsmp.warn("[RLX] session: " .. tostring(res.err) .. " (attempt " .. attempt .. ")")
    lsmp.wait(2000)
  end
  if not session then
    lsmp.disconnect(L("db_unavailable"))
    return
  end
  lsmp.closeLoadingScreen()
  -- One character per account: play the first one directly.
  if not Config.Multicharacter and #session.chars > 0 then
    local r = Characters.select(session.chars[1].id)
    if r.ok then return end
  end
  Characters.show(session)
end)
