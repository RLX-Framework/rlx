-- RLX Voice (client): range key (a ring on the ground shows the range),
-- radio key (mic open while held), info for the HUD.

if lsmp.gameType() ~= "MP" then return end

local T = RLX.Translator(Locales)

local mode = VoiceConfig.defaultMode
local proximity = nil   -- false: LS:MP refuses the 3D voice on this server
local warned = false
local radio = nil
local talkingRadio = false
local shownAt = nil     -- when the range display started

local function announce()
  local m = VoiceConfig.modes[mode]
  lsmp.emit("rlx_voice:mode", m and m.name, m and T(m.name), proximity ~= false)
end

lsmp.onServer("rlx_voice:mode", function(index, prox)
  mode = math.tointeger(index) or mode
  if prox ~= nil then proximity = prox == true end
  announce()
end)
lsmp.onServer("rlx_voice:radio", function(freq)
  radio = freq
  lsmp.emit("rlx_voice:radio", freq)
end)
lsmp.on("rlx:playerLoaded", function() announce(); lsmp.emit("rlx_voice:radio", radio) end)

-- Keys: actions "voiceRange" and "radio" of the player's settings.
local function sound(name)
  if not VoiceConfig.radio.clicks then return end
  pcall(function() playSoundFrontend(-1, name, "CB_RADIO_SFX", true) end)
end

-- Range: one press goes to the next one. The server keeps it even when the
-- 3D voice is refused (said once): it applies as soon as LS:MP allows it.
RLX.OnKey("voiceRange", function()
  if not RLX.IsPlayerLoaded() then return end
  local nextMode = mode % #VoiceConfig.modes + 1
  lsmp.createThread(function()
    local res = lsmp.callServer("rlx_voice:mode", nextMode)
    if type(res) ~= "table" or not res.mode then return end
    mode = math.tointeger(res.mode) or nextMode
    proximity = res.proximity == true
    announce()
    -- (No message: the ribbon on the ground and the HUD show the range.)
    shownAt = lsmp.getTickCount()
    if not proximity and not warned then
      warned = true
      RLX.ShowNotification(T("proximity_off"), "warning", 9000)
    end
  end)
end)

---------------------------------------------------------------------------
-- The range on the ground: a glowing ribbon at the exact range that follows
-- the ground (slopes, sidewalks), a wave that runs out to it; it fades away.
-- Colors per range (VoiceConfig.display).
---------------------------------------------------------------------------

local D = VoiceConfig.display or {}
local DURATION = D.duration or 2600
local WAVE = D.waveMs or 700
local SEGMENTS = D.segments or 72
local ring = nil -- { center, radius, points = { {x, y, z} } }: measured once per place

local function groundAt(x, y, z)
  local ok, found, gz = pcall(getGroundZFor3dCoord, x + 0.0, y + 0.0, z + 2.0, false, 0)
  if ok and found and tonumber(gz) and math.abs(gz - z) < 6.0 then return gz end
  return nil
end

-- The ground height all around, measured once (and again if the player moves).
local function measure(center, radius)
  local pts = {}
  local last = center.z - 0.97
  for i = 0, SEGMENTS - 1 do
    local a = i / SEGMENTS * math.pi * 2
    local x, y = center.x + math.cos(a) * radius, center.y + math.sin(a) * radius
    local z = groundAt(x, y, center.z) or last
    last = z
    pts[i + 1] = { x = x, y = y, z = z }
  end
  return { center = { x = center.x, y = center.y, z = center.z }, radius = radius, points = pts }
end

-- A ribbon on the ground (two layers: a soft glow and a bright core), as
-- wide as D.width meters; `scale` < 1 draws a smaller ring (the wave),
-- between the player's feet and the measured ground.
local function ribbon(c, alpha, scale, width)
  if alpha < 2 then return end
  local pts, n = ring.points, #ring.points
  local cx, cy, cz = ring.center.x, ring.center.y, ring.center.z - 0.97
  local a = math.floor(alpha)
  local half = width / 2
  local function edge(i)
    local p = pts[(i - 1) % n + 1]
    local dx, dy = (p.x - cx), (p.y - cy)
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.001 then len = 0.001 end
    local r = len * scale
    local ux, uy = dx / len, dy / len
    local z = cz + (p.z - cz) * scale + 0.05
    return cx + ux * (r - half), cy + uy * (r - half), cx + ux * (r + half), cy + uy * (r + half), z
  end
  local ix1, iy1, ox1, oy1, z1 = edge(1)
  for i = 2, n + 1 do
    local ix2, iy2, ox2, oy2, z2 = edge(i)
    -- Both faces: the game draws a triangle from one side only.
    drawPoly(ix1, iy1, z1, ox1, oy1, z1, ox2, oy2, z2, c[1], c[2], c[3], a)
    drawPoly(ox2, oy2, z2, ox1, oy1, z1, ix1, iy1, z1, c[1], c[2], c[3], a)
    drawPoly(ix1, iy1, z1, ox2, oy2, z2, ix2, iy2, z2, c[1], c[2], c[3], a)
    drawPoly(ix2, iy2, z2, ox2, oy2, z2, ix1, iy1, z1, c[1], c[2], c[3], a)
    ix1, iy1, ox1, oy1, z1 = ix2, iy2, ox2, oy2, z2
  end
end

local function band(c, alpha, scale)
  local w = D.width or 0.12
  ribbon(c, alpha * 0.28, scale, w * 3.5) -- glow
  ribbon(c, alpha, scale, w)              -- core
end
local function drawRange(now)
  local m = VoiceConfig.modes[mode]
  if not m then return end
  local t = now - shownAt
  local c = (D.colors or {})[m.name] or { 61, 139, 255 }
  local fade = t > DURATION * 0.6 and math.max(0, 1 - (t - DURATION * 0.6) / (DURATION * 0.4)) or 1
  local p = getEntityCoords(playerPedId(), true)
  if not ring or ring.radius ~= m.range or (p.x - ring.center.x) ^ 2 + (p.y - ring.center.y) ^ 2 > 1.0 then
    ring = measure(p, m.range)
  end
  band(c, 220 * fade, 1.0)
  -- Two waves leaving the player, one after the other.
  for i = 0, 1 do
    local w = (t - i * (WAVE * 0.55)) / WAVE
    if w > 0.04 and w < 1 then band(c, 170 * (1 - w) * fade, w) end
  end
end
lsmp.onTick(function()
  if not RLX.IsPlayerLoaded() then return end
  if shownAt then
    local now = lsmp.getTickCount()
    if now - shownAt > DURATION then shownAt, ring = nil, nil else drawRange(now) end
  end
  -- Radio: mic open while the key is held.
  if radio and VoiceConfig.radio.enabled then
    local now = RLX.IsKeyDown("radio") and not RLX.IsDead()
    if now ~= talkingRadio then
      talkingRadio = now
      lsmp.createThread(function()
        lsmp.callServer("rlx_voice:radioTalk", now)
        pcall(lsmp.voice.setTalking, now)
        sound(now and "Start_Squelch" or "End_Squelch")
      end)
    end
  elseif talkingRadio then
    talkingRadio = false
    pcall(lsmp.voice.setTalking, false)
  end
end)

-- Resource restarted in game.
if RLX.IsPlayerLoaded() then announce() end
