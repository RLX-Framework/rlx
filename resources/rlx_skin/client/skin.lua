-- RLX Skin: the appearance of a freemode ped (reading, default values,
-- applying, limits). No screen here: see client/main.lua.
--
-- Shape of an appearance (text keys only: it travels and is saved):
--   headBlend = { shapeFirst, shapeSecond, skinFirst, skinSecond, shapeMix, skinMix }
--   face      = { f0 = -1..1, ..., f19 }
--   overlays  = { o0 = { index (255 = aucun), opacity, color }, ..., o12 }
--   hair      = { style, texture, color, highlight, c, l }
--   eyeColor  = 0..31
--   components = { c1 = { d, t, c, l }, c3, c4, c5, c6, c7, c8, c9, c10, c11 }
--   props     = { p0 = { d (-1 = none), t, c, l }, p1, p2, p6, p7 }
-- c, l: the clothing collection of the piece and its index inside it
-- (RLX.StampClothes when saving). The piece is found by them first: a skin
-- keeps its clothes when the server adds clothing packs.

Skin = {}

Skin.COMPONENTS = { 1, 3, 4, 5, 6, 7, 8, 9, 10, 11 }
Skin.PROPS = { 0, 1, 2, 6, 7 }

function Skin.copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = Skin.copy(x) end
  return out
end
Skin.OVERLAYS = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }
-- Color type of a layer: 1 = hair, 2 = makeup.
Skin.OVERLAY_COLOR = { [1] = 1, [2] = 1, [10] = 1, [4] = 2, [5] = 2, [8] = 2 }
-- Number of known layers if the counting native is missing.
local OVERLAY_FALLBACK = { [0] = 24, 29, 34, 15, 75, 7, 12, 11, 10, 18, 17, 12, 1 }

-- Natives sometimes change names between versions of the natives
-- database: take the first one that exists.
local function native(...)
  for _, name in ipairs({ ... }) do
    local ok, f = pcall(function() return _ENV[name] end)
    if ok and type(f) == "function" then return f end
  end
  return nil
end

local N = {
  hairTint = native("setPedHairTint", "setPedHairColor"),
  numHairColors = native("getNumPedHairTints", "getNumHairColors"),
  numMakeupColors = native("getNumPedMakeupTints", "getNumMakeupColors"),
  eyeColor = native("setHeadBlendEyeColor", "setPedEyeColor"),
  overlayNum = native("getPedHeadOverlayNum", "getNumHeadOverlayValues"),
  overlayTint = native("setPedHeadOverlayTint", "setPedHeadOverlayColor"),
  faceFeature = native("setPedMicroMorph", "setPedFaceFeature"),
}

local function int(v, lo, hi, default)
  v = math.tointeger(tonumber(v) or default) or default
  if lo and v < lo then v = lo end
  if hi and v > hi then v = hi end
  return v
end

local function float(v, lo, hi, default)
  v = tonumber(v)
  if not v or v ~= v then v = default end
  return math.max(lo, math.min(hi, v)) + 0.0
end

local function count(f, ...)
  if not f then return nil end
  local ok, n = pcall(f, ...)
  if ok and math.type(n) == "integer" then return n end
  return nil
end

---------------------------------------------------------------------------
-- Limits for the current ped
---------------------------------------------------------------------------

function Skin.limits(ped, s)
  local L = { components = {}, props = {}, overlays = {}, parents = 45, eyes = 31 }
  for _, c in ipairs(Skin.COMPONENTS) do
    local d = math.max(0, (getNumberOfPedDrawableVariations(ped, c) or 1) - 1)
    local cur = s.components["c" .. c].d
    local t = math.max(0, (getNumberOfPedTextureVariations(ped, c, cur) or 1) - 1)
    L.components["c" .. c] = { d = d, t = t }
  end
  for _, p in ipairs(Skin.PROPS) do
    local d = math.max(-1, (getNumberOfPedPropDrawableVariations(ped, p) or 0) - 1)
    local cur = s.props["p" .. p].d
    local t = cur >= 0 and math.max(0, (getNumberOfPedPropTextureVariations(ped, p, cur) or 1) - 1) or 0
    L.props["p" .. p] = { d = d, t = t }
  end
  for _, o in ipairs(Skin.OVERLAYS) do
    L.overlays["o" .. o] = math.max(0, (count(N.overlayNum, o) or OVERLAY_FALLBACK[o] or 1) - 1)
  end
  L.hair = {
    styles = math.max(0, (getNumberOfPedDrawableVariations(ped, 2) or 1) - 1),
    textures = math.max(0, (getNumberOfPedTextureVariations(ped, 2, s.hair.style) or 1) - 1),
    colors = math.max(0, (count(N.numHairColors) or 64) - 1),
  }
  L.makeupColors = math.max(0, (count(N.numMakeupColors) or 64) - 1)
  return L
end

---------------------------------------------------------------------------
-- Starting appearance: the one the game gives the ped, read from it
---------------------------------------------------------------------------

function Skin.default(ped, sex)
  setPedDefaultComponentVariation(ped)
  local s = {
    v = 1, sex = sex,
    headBlend = sex == "f"
      and { shapeFirst = 21, shapeSecond = 0, skinFirst = 21, skinSecond = 0, shapeMix = 0.0, skinMix = 0.0 }
      or { shapeFirst = 0, shapeSecond = 0, skinFirst = 0, skinSecond = 0, shapeMix = 0.0, skinMix = 0.0 },
    face = {}, overlays = {}, components = {}, props = {},
    hair = { style = 0, texture = 0, color = 0, highlight = 0 },
    eyeColor = 0,
  }
  for i = 0, 19 do s.face["f" .. i] = 0.0 end
  for _, o in ipairs(Skin.OVERLAYS) do s.overlays["o" .. o] = { index = 255, opacity = 1.0, color = 0 } end
  for _, c in ipairs(Skin.COMPONENTS) do
    s.components["c" .. c] = { d = getPedDrawableVariation(ped, c) or 0, t = getPedTextureVariation(ped, c) or 0 }
  end
  for _, p in ipairs(Skin.PROPS) do s.props["p" .. p] = { d = -1, t = 0 } end
  s.hair.style = getPedDrawableVariation(ped, 2) or 0
  return s
end

-- A piece { d, t, c, l } as this game knows it: the drawable of its
-- collection when it has one (the packs of this server may have moved it).
local function optInt(v, lo, hi)
  local n = math.tointeger(tonumber(v))
  if n == nil or n < lo or n > hi then return nil end
  return n
end

local function piece(kind, slot, x, dmin, dflt)
  local c = (type(x.c) == "string" and #x.c > 0 and #x.c <= 64) and x.c or optInt(x.c, 0, 4294967295)
  local l = optInt(x.l, 0, 254)
  if c == nil or l == nil then c, l = nil, nil end
  local d = int(x.d, dmin, 65535, dflt)
  if c ~= nil then d = int(RLX.GetClothingDrawable(kind, slot, { d = d, c = c, l = l }), dmin, 65535, d) end
  return d, c, l
end

-- An appearance coming from the database or another script: completed and
-- brought within limits, so no crazy value is ever sent to the game.
function Skin.clean(ped, s, sex)
  local base = Skin.default(ped, sex)
  if type(s) ~= "table" then return base end
  local out = base
  if type(s.headBlend) == "table" then
    local h = s.headBlend
    out.headBlend = {
      shapeFirst = int(h.shapeFirst, 0, 45, base.headBlend.shapeFirst), shapeSecond = int(h.shapeSecond, 0, 45, 0),
      skinFirst = int(h.skinFirst, 0, 45, base.headBlend.skinFirst), skinSecond = int(h.skinSecond, 0, 45, 0),
      shapeMix = float(h.shapeMix, 0, 1, 0), skinMix = float(h.skinMix, 0, 1, 0),
    }
  end
  if type(s.face) == "table" then
    for i = 0, 19 do out.face["f" .. i] = float(s.face["f" .. i], -1, 1, 0) end
  end
  if type(s.overlays) == "table" then
    for _, o in ipairs(Skin.OVERLAYS) do
      local x = s.overlays["o" .. o]
      if type(x) == "table" then
        out.overlays["o" .. o] = { index = int(x.index, 0, 255, 255), opacity = float(x.opacity, 0, 1, 1), color = int(x.color, 0, 63, 0) }
      end
    end
  end
  if type(s.hair) == "table" then
    local style, hc, hl = piece("component", 2, { d = s.hair.style, c = s.hair.c, l = s.hair.l }, 0, base.hair.style)
    out.hair = { style = style, texture = int(s.hair.texture, 0, 50, 0), color = int(s.hair.color, 0, 63, 0), highlight = int(s.hair.highlight, 0, 63, 0), c = hc, l = hl }
  end
  out.eyeColor = int(s.eyeColor, 0, 31, 0)
  if type(s.components) == "table" then
    for _, c in ipairs(Skin.COMPONENTS) do
      local x = s.components["c" .. c]
      if type(x) == "table" then
        local d, pc, pl = piece("component", c, x, 0, base.components["c" .. c].d)
        out.components["c" .. c] = { d = d, t = int(x.t, 0, 50, 0), c = pc, l = pl }
      end
    end
  end
  if type(s.props) == "table" then
    for _, p in ipairs(Skin.PROPS) do
      local x = s.props["p" .. p]
      if type(x) == "table" then
        local d, pc, pl = piece("prop", p, x, -1, -1)
        if d < 0 then pc, pl = nil, nil end
        out.props["p" .. p] = { d = d, t = int(x.t, 0, 50, 0), c = pc, l = pl }
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Applying to the ped
---------------------------------------------------------------------------

function Skin.apply(ped, s)
  local h = s.headBlend
  setPedHeadBlendData(ped, h.shapeFirst, h.shapeSecond, 0, h.skinFirst, h.skinSecond, 0, h.shapeMix, h.skinMix, 0.0, false)
  if N.faceFeature then
    for i = 0, 19 do N.faceFeature(ped, i, s.face["f" .. i] + 0.0) end
  end
  for _, o in ipairs(Skin.OVERLAYS) do
    local x = s.overlays["o" .. o]
    setPedHeadOverlay(ped, o, x.index, x.opacity + 0.0)
    local ct = Skin.OVERLAY_COLOR[o]
    if ct and N.overlayTint then N.overlayTint(ped, o, ct, x.color, x.color) end
  end
  setPedComponentVariation(ped, 2, s.hair.style, s.hair.texture, 0)
  if N.hairTint then N.hairTint(ped, s.hair.color, s.hair.highlight) end
  if N.eyeColor then N.eyeColor(ped, s.eyeColor) end
  for _, c in ipairs(Skin.COMPONENTS) do
    local x = s.components["c" .. c]
    setPedComponentVariation(ped, c, x.d, x.t, 0)
  end
  for _, p in ipairs(Skin.PROPS) do
    local x = s.props["p" .. p]
    if x.d < 0 then clearPedProp(ped, p) else setPedPropIndex(ped, p, x.d, x.t, true) end
  end
end

-- A value changed in the editor: path "components.c11.d", "face.f3"...
-- Returns true if the path is known. The limits are the ped's.
function Skin.set(ped, s, path, value)
  local a, b, c = tostring(path):match("^(%w+)%.?(%w*)%.?(%w*)$")
  if not a then return false end
  local L = Skin.limits(ped, s)
  if a == "headBlend" then
    if b == "shapeMix" or b == "skinMix" then s.headBlend[b] = float(value, 0, 1, 0)
    elseif s.headBlend[b] ~= nil then s.headBlend[b] = int(value, 0, L.parents, 0)
    else return false end
  elseif a == "face" and s.face[b] ~= nil then
    s.face[b] = float(value, -1, 1, 0)
  elseif a == "overlays" and s.overlays[b] then
    local x = s.overlays[b]
    if c == "index" then
      -- 255 (or negative) = none; otherwise within the layer's limits.
      local n = tonumber(value)
      if not n or n < 0 or n == 255 then x.index = 255 else x.index = int(n, 0, L.overlays[b], 255) end
    elseif c == "opacity" then x.opacity = float(value, 0, 1, 1)
    elseif c == "color" then x.color = int(value, 0, Skin.OVERLAY_COLOR[tonumber(b:sub(2))] == 2 and L.makeupColors or L.hair.colors, 0)
    else return false end
  elseif a == "hair" and s.hair[b] ~= nil then
    if b == "style" then s.hair.style = int(value, 0, L.hair.styles, 0); s.hair.texture = 0; s.hair.c, s.hair.l = nil, nil
    elseif b == "texture" then s.hair.texture = int(value, 0, L.hair.textures, 0)
    else s.hair[b] = int(value, 0, L.hair.colors, 0) end
  elseif a == "eyeColor" then
    s.eyeColor = int(value, 0, L.eyes, 0)
  elseif a == "components" and s.components[b] then
    if c == "d" then s.components[b].d = int(value, 0, L.components[b].d, 0); s.components[b].t = 0; s.components[b].c, s.components[b].l = nil, nil
    elseif c == "t" then s.components[b].t = int(value, 0, L.components[b].t, 0)
    else return false end
  elseif a == "props" and s.props[b] then
    if c == "d" then s.props[b].d = int(value, -1, L.props[b].d, -1); s.props[b].t = 0; s.props[b].c, s.props[b].l = nil, nil
    elseif c == "t" then s.props[b].t = int(value, 0, L.props[b].t, 0)
    else return false end
  else
    return false
  end
  Skin.apply(ped, s)
  return true
end
