-- RLX (client): draws the server's snow ("rlx:snow", server/seasons.lua) with
-- LS:MP's lsmp.snow. The layer of snow settles or melts over `seconds`; the
-- game's own snow (white ground, snowy footsteps) comes with the second half
-- of the layer. A client that cannot draw the layer (lsmp.snow.isSupported)
-- still gets the game's own snow.

if lsmp.gameType() ~= "MP" then return end

local SNOW = type(lsmp.snow) == "table" and lsmp.snow or nil
local cur = { coverage = 0, layer = false, native = false }
local job = 0
local last = nil

-- The layer is drawn unless the server turned it off (layer = false), or the
-- player did (/snowlayer) on a server that lets them (Config.Seasons.playerChoice).
local function layerWanted(state)
  if state.layer == false then return false end
  local allowed = Config.Seasons and Config.Seasons.playerChoice == true
  local mine = Client and Client.settings and Client.settings.snowLayer
  return not (allowed and mine == false)
end

local function call(name, ...)
  local f = SNOW and SNOW[name]
  if type(f) ~= "function" then return nil end
  local ok, r = pcall(f, ...)
  return ok and r or nil
end

local function apply(state, instant)
  if not SNOW then return end
  job = job + 1
  local mine = job
  state = type(state) == "table" and state or {}
  last = state
  local on = state.enabled == true
  local target = on and Util.clamp(Util.toNumber(state.coverage) or 1, 0, 1) or 0
  local depth = Util.toNumber(state.depth)
  if depth then call("setDepth", Util.clamp(depth, 0.03, 0.8)) end
  call("setTracks", state.tracks ~= false)
  local useLayer = on and layerWanted(state)
  if useLayer and not cur.layer then
    call("setCoverage", instant and target or cur.coverage)
    call("setEnabled", true)
    cur.layer = true
  elseif not useLayer and cur.layer and (not on and instant or on) then
    -- Turned off for this player (or by the server): at once.
    call("setEnabled", false)
    cur.layer = false
  end
  local ms = instant and 0 or math.max(0, (Util.toNumber(state.seconds) or 0) * 1000)
  lsmp.createThread(function()
    local from, t0 = cur.coverage, lsmp.nowMs()
    while mine == job do
      local k = ms <= 0 and 1 or math.min(1, (lsmp.nowMs() - t0) / ms)
      local c = from + (target - from) * k
      cur.coverage = c
      if cur.layer then call("setCoverage", c) end
      local native = on and state.native == true and c >= 0.5
      if native ~= cur.native then
        call("setNative", native)
        cur.native = native
      end
      if k >= 1 then break end
      lsmp.wait(250)
    end
    if mine == job and not on and cur.layer then
      call("setEnabled", false)
      cur.layer = false
    end
  end)
end

-- Arrival (and rlx reloaded): the snow as it is, without falling again.
lsmp.createThread(function()
  apply(lsmp.getGlobalMeta("rlx:snow"), true)
end)

lsmp.on("metaChange", function(_, _, _, value)
  apply(value, false)
  lsmp.emit("rlx:snowChanged", value)
end, { scope = "global", key = "rlx:snow" })

lsmp.on("metaChange", function(_, _, _, value)
  lsmp.emit("rlx:seasonChanged", value)
end, { scope = "global", key = "rlx:season" })

lsmp.onServer("rlx:snowClearTracks", function() call("clearTracks") end)

-- /snowlayer: the player's own choice, applied at once.
lsmp.on("rlx:settingChanged", function(key)
  if key == "snowLayer" and last then apply(last, true) end
end)

-- rlx stops: the player's own snow settings come back (LS:MP does it), the
-- state here starts again from nothing.
lsmp.on("resourceStop", function(name)
  if name == "rlx" then job = job + 1 end
end)

Seasons = { snowSupported = function() return SNOW ~= nil and call("isSupported") == true end }
