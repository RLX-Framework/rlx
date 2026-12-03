-- RLX (client): shows the decals of the server (server/decals.lua) on this
-- client. LS:MP decals are local: RLX places each one here, places it again
-- when its vehicle streams back in, and hides it outside its instance.

if lsmp.gameType() ~= "MP" then return end

Decals = { list = {}, live = {}, textures = {}, loading = {} }

local createDecal = Util.api("createDecal")
local createTexture = Util.api("createTexture")
local releaseTexture = Util.api("releaseTexture")

local function myDimension()
  local ok, d = pcall(lsmp.getPlayerDimension, lsmp.getLocalPlayer())
  return ok and d or 0
end

local function drop(id)
  local h = Decals.live[id]
  Decals.live[id] = nil
  if h then pcall(function() h:destroy() end) end
end

-- A texture nobody uses any more is released.
local function releaseUnused()
  for key, tex in pairs(Decals.textures) do
    local used = false
    for _, d in pairs(Decals.list) do if d.imageKey == key then used = true; break end end
    if not used then
      Decals.textures[key] = nil
      if releaseTexture then pcall(releaseTexture, tex) end
    end
  end
end

local function loadTexture(key)
  if Decals.textures[key] or Decals.loading[key] or not createTexture then return end
  Decals.loading[key] = true
  lsmp.createThread(function()
    local res = lsmp.callServer("rlx:decalImage", key)
    Decals.loading[key] = nil
    local data = type(res) == "table" and res.ok and type(res.data) == "table" and res.data.data or nil
    if not data then return lsmp.warn("[RLX] decal image " .. tostring(key) .. ": " .. tostring(type(res) == "table" and res.err or res)) end
    local tex, err = createTexture({ data = data })
    if not tex then return lsmp.warn("[RLX] decal image refused (" .. tostring(err or lsmp.getLastError()) .. ")") end
    Decals.textures[key] = tex
    for _, d in pairs(Decals.list) do if d.imageKey == key then Decals.show(d) end end
  end)
end

function Decals.show(d)
  if not createDecal then return false end
  if d.dimension and d.dimension ~= myDimension() then drop(d.id); return false end
  local h = Decals.live[d.id]
  if h then
    local ok, valid = pcall(function() return h:isValid() end)
    if ok and valid then return true end
    Decals.live[d.id] = nil
  end
  local tex = Decals.textures[d.imageKey]
  if not tex then loadTexture(d.imageKey); return false end
  local opts = { texture = tex, position = d.position, direction = d.direction, rotation = d.rotation,
    width = d.width, height = d.height, depth = d.depth, color = d.color, opacity = d.opacity,
    longRange = d.longRange, visible = d.visible }
  if d.netId then
    local ok, ent = pcall(lsmp.getEntityFromNetId, d.netId)
    if not ok or not ent or ent == 0 then return false end -- not streamed in: later
    opts.entity = ent
  end
  local ok, handle, err = pcall(createDecal, opts)
  if not ok or not handle then
    if not d.warned then
      d.warned = true
      lsmp.warn("[RLX] decal " .. tostring(d.id) .. ": " .. tostring(ok and (err or lsmp.getLastError()) or handle))
    end
    return false
  end
  Decals.live[d.id] = handle
  return true
end

lsmp.onServer("rlx:decal:set", function(d)
  if type(d) ~= "table" or d.id == nil then return end
  local old = Decals.list[d.id]
  -- Same image and entity: change it in place; otherwise place it again.
  local h = Decals.live[d.id]
  if h and old and old.imageKey == d.imageKey and old.netId == d.netId and (d.dimension == nil or d.dimension == myDimension()) then
    Decals.list[d.id] = d
    local ok = pcall(function() return h:update({ position = d.position, direction = d.direction, rotation = d.rotation,
      width = d.width, height = d.height, depth = d.depth, color = d.color, opacity = d.opacity, longRange = d.longRange, visible = d.visible }) end)
    if ok then return end
  end
  drop(d.id)
  Decals.list[d.id] = d
  Decals.show(d)
  if old and old.imageKey ~= d.imageKey then releaseUnused() end
end)

lsmp.onServer("rlx:decal:remove", function(id)
  drop(id)
  Decals.list[id] = nil
  releaseUnused()
end)

-- A vehicle comes back near the player: its decals with it.
lsmp.on("entityStreamIn", function(netId)
  for _, d in pairs(Decals.list) do if d.netId == netId then Decals.show(d) end end
end)
local function dimensionChanged()
  for id, d in pairs(Decals.list) do
    if d.dimension and d.dimension ~= myDimension() then drop(id) else Decals.show(d) end
  end
end
lsmp.on("rlx:instanceChanged", dimensionChanged)
lsmp.on("playerDimensionChange", function(pid) if pid == lsmp.getLocalPlayer() then dimensionChanged() end end)

-- The list on arrival (and after a reload of rlx), then a light check:
-- the game drops a decal with its entity, RLX places it again.
lsmp.createThread(function()
  if not createDecal then return end
  lsmp.wait(1500)
  local res = lsmp.callServer("rlx:decals")
  if type(res) == "table" and res.ok and type(res.data) == "table" then
    for _, d in ipairs(res.data.list or {}) do
      if Decals.list[d.id] == nil then Decals.list[d.id] = d; Decals.show(d) end
    end
  end
  while true do
    lsmp.wait(2000)
    for _, d in pairs(Decals.list) do Decals.show(d) end
  end
end)

lsmp.on("resourceStop", function(name)
  if name ~= "rlx" then return end
  for id in pairs(Decals.live) do drop(id) end
end)
