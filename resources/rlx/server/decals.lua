-- RLX (server): decals seen by every player (LS:MP 0.6.10+).
--
-- LS:MP draws a decal (an image projected onto a wall, the ground or a
-- vehicle) on ONE client only. RLX keeps the list on the server and every
-- client shows it: players who join later, vehicles that stream back in,
-- instances (dimension) included.
--
--   RLX.AddDecal({ image = "img/poster.png", position = { x, y, z }, width = 2, height = 3 })
--   RLX.AddDecal({ image = "img/logo.png", entity = netId, position = { x = -0.95, y = 0, z = 0.3 },
--                  direction = { x = 1, y = 0, z = 0 }, width = 1.2, height = 0.6, depth = 0.6 })
--
-- image: a PNG / JPEG / WebP file of YOUR resource (read by lib/rlx.lua), or
-- data: the bytes of an image. The same image is sent once to each client.

Decals = { list = {}, images = {}, imageUse = {}, auto = 0 }

local MAX_IMAGE = 8 * 1024 * 1024
local MAX_DECALS = 2000

local function num(v, lo, hi)
  v = Util.toNumber(v)
  if v == nil then return nil end
  return Util.clamp(v + 0.0, lo, hi)
end

local function color(c)
  if type(c) ~= "table" then return nil end
  local r, g, b, a = c.r or c[1], c.g or c[2], c.b or c[3], c.a or c[4]
  r, g, b = Util.toInt(r), Util.toInt(g), Util.toInt(b)
  if not r or not g or not b then return nil end
  return { r = Util.clamp(r, 0, 255), g = Util.clamp(g, 0, 255), b = Util.clamp(b, 0, 255), a = a and Util.clamp(Util.toInt(a) or 255, 0, 255) or nil }
end

-- What a client needs to place the decal (no image bytes).
local function look(def, into)
  into = into or {}
  if def.position ~= nil then into.position = Util.vec(def.position) end
  if def.direction ~= nil then
    local d = Util.vec(def.direction)
    if d and (d.x ~= 0 or d.y ~= 0 or d.z ~= 0) then into.direction = d end
  end
  if def.rotation ~= nil then into.rotation = num(def.rotation, -3600, 3600) end
  if def.width ~= nil then into.width = num(def.width, 0.01, 50) end
  if def.height ~= nil then into.height = num(def.height, 0.01, 50) end
  if def.depth ~= nil then into.depth = num(def.depth, 0.05, 20) end
  if def.opacity ~= nil then into.opacity = num(def.opacity, 0, 1) end
  if def.color ~= nil then into.color = color(def.color) end
  if def.longRange ~= nil then into.longRange = def.longRange == true end
  if def.visible ~= nil then into.visible = def.visible ~= false end
  if def.dimension ~= nil then into.dimension = Util.toInt(def.dimension) end
  return into
end

-- FNV-1a over up to 4096 bytes spread across the image: same image, same key.
local function fingerprint(data)
  local h, n = 2166136261, #data
  local step = math.max(1, n // 4096)
  for i = 1, n, step do
    h = ((h ~ data:byte(i)) * 16777619) & 0xffffffff
  end
  return string.format("%08x", h)
end

local function imageKey(owner, name, data)
  return tostring(owner) .. ":" .. tostring(name or "data") .. ":" .. #data .. ":" .. fingerprint(data)
end

local function useImage(key, delta)
  local n = (Decals.imageUse[key] or 0) + delta
  if n <= 0 then Decals.imageUse[key], Decals.images[key] = nil, nil else Decals.imageUse[key] = n end
end

-- def: see the top of this file. Returns the decal id, or nil and the reason.
function Decals.add(def, owner)
  if type(def) ~= "table" then return nil, "decal definition expected" end
  local id = def.id ~= nil and tostring(def.id) or nil
  if not id then Decals.auto = Decals.auto + 1; id = tostring(owner) .. "_decal" .. Decals.auto end
  local d = look(def, { id = id, owner = owner })
  if not d.position then return nil, "position expected" end
  if def.entity ~= nil then
    d.netId = Util.toInt(def.entity)
    if not d.netId or not lsmp.entityExists(d.netId) then return nil, "unknown entity" end
    local t = lsmp.getEntityType(d.netId)
    if t ~= "vehicle" and t ~= "object" then return nil, "decals go on vehicles and objects only" end
    if math.abs(d.position.x) > 100 or math.abs(d.position.y) > 100 or math.abs(d.position.z) > 100 then return nil, "position: 100 m from the entity at most" end
  end
  -- The image: bytes from the lib (def.data), or another decal's image (def.imageKey).
  local key = type(def.imageKey) == "string" and Decals.images[def.imageKey] and def.imageKey or nil
  if not key then
    local data = def.data
    if type(data) ~= "string" or #data == 0 then return nil, def.image and ("image not found: " .. tostring(def.image)) or "image expected" end
    if #data > MAX_IMAGE then return nil, "image over 8 MiB" end
    key = imageKey(owner, def.image, data)
    Decals.images[key] = Decals.images[key] or data
  end
  local old = Decals.list[id]
  if not old then
    local n = 0
    for _ in pairs(Decals.list) do n = n + 1 end
    if n >= MAX_DECALS then return nil, "too many decals (" .. MAX_DECALS .. ")" end
  end
  d.imageKey = key
  useImage(key, 1)
  if old then useImage(old.imageKey, -1) end
  Decals.list[id] = d
  lsmp.emitAllClients("rlx:decal:set", d)
  lsmp.emit("rlx:decalAdded", id, Util.deepCopy(d))
  return id
end

-- Only the options given change (not the image nor the entity).
function Decals.update(id, changes, owner)
  local d = Decals.list[tostring(id)]
  if not d then return false, "unknown decal" end
  if owner and d.owner ~= owner and owner ~= "rlx" then return false, "decal of another resource" end
  if type(changes) ~= "table" then return false, "changes expected" end
  look(changes, d)
  lsmp.emitAllClients("rlx:decal:set", d)
  return true
end

function Decals.remove(id, owner)
  id = tostring(id)
  local d = Decals.list[id]
  if not d then return false end
  if owner and d.owner ~= owner and owner ~= "rlx" then return false, "decal of another resource" end
  Decals.list[id] = nil
  useImage(d.imageKey, -1)
  lsmp.emitAllClients("rlx:decal:remove", id)
  lsmp.emit("rlx:decalRemoved", id)
  return true
end

function Decals.get(id)
  local d = Decals.list[tostring(id)]
  return d and Util.deepCopy(d) or nil
end

function Decals.all(owner)
  local out = {}
  for _, d in pairs(Decals.list) do
    if owner == nil or d.owner == owner then out[#out + 1] = Util.deepCopy(d) end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- A resource's decals go with it; a vehicle's go with the vehicle.
lsmp.on("resourceStop", function(name)
  if name == "rlx" then return end
  for id, d in pairs(Decals.list) do if d.owner == name then Decals.remove(id) end end
end)
lsmp.createThread(function()
  while true do
    lsmp.wait(10000)
    for id, d in pairs(Decals.list) do
      if d.netId and not lsmp.entityExists(d.netId) then Decals.remove(id) end
    end
  end
end)
