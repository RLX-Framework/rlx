-- RLX Voice (server): the built-in voice of LS:MP.
--   "rlx:proximity": one 3D channel for everyone; each player's range
--     (whisper, normal, shout) is set per player.
--   "rlx:radio:<frequency>": flat channels, created on demand. You always
--     listen; you talk only while holding the radio key.
--   "rlx:call:<id>": calls (for a phone resource).
--
-- API for other server resources:
--   lsmp.call("rlx_voice:callStart", sourceA, sourceB) -> call id
--   lsmp.call("rlx_voice:callEnd", id)
--   lsmp.call("rlx_voice:setRadio", source, frequency | nil)
--   lsmp.call("rlx_voice:getRadio", source) -> frequency | nil

-- This resource changes nothing in the game through RLX (rlx rights in the console).
RLX.DeclareRights({})

local V = lsmp.voice
local PROX = "rlx:proximity"
local players = {} -- [source] = { mode, radio, talking }

local T = RLX.Translator(Locales)

local function notify(src, text, kind) lsmp.emitClient(src, "rlx:notify", text, kind or "info") end

if not V then
  lsmp.warn("[rlx_voice] lsmp.voice is not available on this server: no voice.")
  return
end

local function ensure(name, opts)
  if V.channelExists(name) then return true end
  local ok, code = V.createChannel(name, opts)
  if not ok then
    code = code or lsmp.getLastError()
    if code == "denied" and opts and opts.spatial then
      lsmp.warn("[rlx_voice] LS:MP refuses 3D (proximity) voice on this server (code \"denied\"): it needs an LS:MP Patreon Bronze, Silver or Gold plan of the server owner (Token in server.cfg). The radio and calls work without it.")
    else
      lsmp.warn(("[rlx_voice] channel %s refused: %s (voice.manage capability?)"):format(name, tostring(code)))
    end
    return false
  end
  return true
end

local normal = VoiceConfig.modes[VoiceConfig.defaultMode] or VoiceConfig.modes[1]
local proximity = ensure(PROX, { spatial = true, range = normal.range })

local function join(src)
  if players[src] then return end
  players[src] = { mode = VoiceConfig.defaultMode }
  if proximity then
    V.setPlayerChannel(src, PROX, "both")
    V.setPlayerRange(src, PROX, normal.range)
  end
  -- The range is chosen and shown even when LS:MP refuses the 3D voice
  -- (the HUD says so): it applies as soon as the server has it.
  lsmp.emitClient(src, "rlx_voice:mode", VoiceConfig.defaultMode, proximity == true)
end

for _, src in ipairs(lsmp.getPlayers()) do join(src) end
lsmp.on("playerJoin", function(src) join(src) end)

---------------------------------------------------------------------------
-- Range
---------------------------------------------------------------------------

-- Returns { mode, proximity }: proximity = false when LS:MP refuses the 3D
-- voice on this server (the range is kept, it applies once it is allowed).
lsmp.onCall("rlx_voice:mode", function(source, index)
  index = math.tointeger(tonumber(index) or 0)
  local p = players[source]
  local m = index and VoiceConfig.modes[index]
  if not p or not m then return nil end
  p.mode = index
  if proximity then V.setPlayerRange(source, PROX, m.range) end
  return { mode = index, proximity = proximity == true }
end)

-- For other resources: lsmp.call("rlx_voice:getMode", source) -> index, name, range.
lsmp.onCall("rlx_voice:getMode", function(caller, src)
  if caller ~= nil then return nil end
  local p = players[src]
  local m = p and VoiceConfig.modes[p.mode]
  if not m then return nil end
  return p.mode, m.name, m.range
end)

---------------------------------------------------------------------------
-- Radio
---------------------------------------------------------------------------

local function radioName(freq) return "rlx:radio:" .. freq end

local function leaveRadio(src, silent)
  local p = players[src]
  if not p or not p.radio then return end
  local name = radioName(p.radio)
  V.removePlayerChannel(src, name)
  p.radio, p.talking = nil, false
  if #V.getChannelPlayers(name) == 0 then V.destroyChannel(name) end
  lsmp.emitClient(src, "rlx_voice:radio", nil)
  if not silent then notify(src, T("radio_left")) end
end

local function canUse(src, freq)
  local cfg = VoiceConfig.radio
  local x = RLX.GetPlayer(src)
  if not x then return false end
  if cfg.requireItem and x.getItemCount(cfg.requireItem) < 1 then return false, T("radio_need_item") end
  local jobs = cfg.restricted[freq]
  if jobs then
    local job = x.job and x.job.name
    local ok = false
    for _, j in ipairs(jobs) do if j == job then ok = true end end
    if not ok then return false, T("radio_restricted") end
  end
  return true
end

local function joinRadio(src, freq)
  local cfg = VoiceConfig.radio
  freq = math.tointeger(tonumber(freq))
  if not freq or freq < cfg.minFrequency or freq > cfg.maxFrequency then return false, T("radio_bad", cfg.minFrequency, cfg.maxFrequency) end
  local ok, why = canUse(src, freq)
  if not ok then return false, why end
  leaveRadio(src, true)
  local name = radioName(freq)
  if not ensure(name, { spatial = false, priority = 1 }) then return false, "?" end
  V.setPlayerChannel(src, name, "listen")
  players[src].radio = freq
  lsmp.emitClient(src, "rlx_voice:radio", freq)
  return true
end

-- Talking on the radio: the role switches to "both" while pressing.
lsmp.onCall("rlx_voice:radioTalk", function(source, on)
  local p = players[source]
  if not p or not p.radio then return false end
  if on and not canUse(source, p.radio) then leaveRadio(source); return false end
  p.talking = on == true
  V.setPlayerChannel(source, radioName(p.radio), on and "both" or "listen")
  return true
end)

if VoiceConfig.radio.enabled then
  RLX.RegisterCommand("radio", {
    help = T("radio_help"), permission = false, console = false,
    params = { { name = "radio_frequency", type = "string", optional = true } },
  }, function(ctx, a)
    local v = a.radio_frequency
    if not v then
      local p = players[ctx.source]
      return ctx.reply(p and p.radio and T("radio_joined", p.radio) or T("radio_usage"), "info")
    end
    if v == "off" or v == "0" then return leaveRadio(ctx.source) end
    local ok, err = joinRadio(ctx.source, v)
    ctx.reply(ok and T("radio_joined", v) or err, ok and "success" or "error")
  end)

  -- Using the radio from the inventory: pick a frequency.
  if VoiceConfig.radio.requireItem then
    RLX.RegisterUsableItem(VoiceConfig.radio.requireItem, function(source)
      local p = players[source]
      local a = RLX.Input(source, { title = "Radio", fields = {
        { name = "freq", label = T("freq_field"), type = "number", default = p and p.radio or 1, min = 0, max = VoiceConfig.radio.maxFrequency, required = true },
      } })
      if not a then return end
      if tonumber(a.freq) == 0 then return leaveRadio(source) end
      local ok, err = joinRadio(source, a.freq)
      notify(source, ok and T("radio_joined", a.freq) or err, ok and "success" or "error")
    end)
  end

  -- No more radio in the inventory, or job change: check.
  local function recheck(src)
    local p = players[src]
    if p and p.radio and not canUse(src, p.radio) then leaveRadio(src) end
  end
  RLX.On("itemRemoved", function(src) recheck(src) end)
  RLX.On("jobChanged", function(src) recheck(src) end)
end

---------------------------------------------------------------------------
-- Unconscious: no more voice
---------------------------------------------------------------------------

if VoiceConfig.muteDead then
  RLX.On("playerDied", function(src) V.setPlayerMuted(src, true) end)
  RLX.On("playerRevived", function(src) V.setPlayerMuted(src, false) end)
  RLX.On("playerRespawned", function(src) V.setPlayerMuted(src, false) end)
  RLX.On("playerLoaded", function(src)
    local x = RLX.GetPlayer(src)
    V.setPlayerMuted(src, x ~= nil and x.isDead() == true)
  end)
end

---------------------------------------------------------------------------
-- Calls (for a phone)
---------------------------------------------------------------------------

local calls, nextCall = {}, 0

lsmp.onCall("rlx_voice:callStart", function(caller, a, b)
  if caller ~= nil then return nil end
  a, b = math.tointeger(a), math.tointeger(b)
  if not a or not b or not lsmp.playerExists(a) or not lsmp.playerExists(b) then return nil end
  nextCall = nextCall + 1
  local name = "rlx:call:" .. nextCall
  if not ensure(name, { spatial = false, priority = 2 }) then return nil end
  V.setPlayerChannel(a, name, "both")
  V.setPlayerChannel(b, name, "both")
  calls[nextCall] = { a, b }
  return nextCall
end)

lsmp.onCall("rlx_voice:callEnd", function(caller, id)
  if caller ~= nil then return nil end
  id = math.tointeger(id)
  if not id or not calls[id] then return false end
  V.destroyChannel("rlx:call:" .. id)
  calls[id] = nil
  return true
end)

lsmp.onCall("rlx_voice:setRadio", function(caller, src, freq)
  if caller ~= nil then return nil end
  if freq == nil then leaveRadio(src); return true end
  return joinRadio(src, freq)
end)
lsmp.onCall("rlx_voice:getRadio", function(caller, src)
  if caller ~= nil then return nil end
  return players[src] and players[src].radio or nil
end)

lsmp.on("playerLeave", function(src)
  leaveRadio(src, true)
  for id, c in pairs(calls) do
    if c[1] == src or c[2] == src then V.destroyChannel("rlx:call:" .. id); calls[id] = nil end
  end
  players[src] = nil
end)
