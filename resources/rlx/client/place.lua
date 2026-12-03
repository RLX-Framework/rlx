-- RLX (client): what the camera looks at, entity centers, and the placement
-- mode (a ghost of the object follows the aim; the player turns it and confirms).
--
--   local hit = RLX.RaycastCamera(10.0)         -- { hit, position, normal, entity, type, netId, model, distance }
--   local spot = RLX.PlaceObject("prop_tool_bench02", { maxDistance = 6 })
--   if spot then lsmp.callServer("myres:place", spot) end   -- the server: RLX.AddProp(spot)
-- spot = { model, coords, heading, rotation, noOffset = true }: given as is to
-- RLX.AddProp, the object stands exactly where the ghost stood.

if lsmp.gameType() ~= "MP" then return end

Place = { active = false }

local function nat(name, ...)
  local args = table.pack(...)
  local res = table.pack(pcall(function() return _ENV[name](table.unpack(args, 1, args.n)) end))
  if not res[1] then return nil end
  return table.unpack(res, 2, res.n)
end

-- A plain { x, y, z } (game vectors do not cross the bridge between resources).
local function plain(v) return Util.isVec(v) and { x = v.x + 0.0, y = v.y + 0.0, z = v.z + 0.0 } or nil end

-- The camera actually drawn (noclip, scripted cameras), else the gameplay one.
local function camera()
  local c, r = nat("getFinalRenderedCamCoord"), nat("getFinalRenderedCamRot", 2)
  if not Util.isVec(c) or not Util.isVec(r) then c, r = nat("getGameplayCamCoord"), nat("getGameplayCamRot", 2) end
  if not Util.isVec(c) or not Util.isVec(r) then return nil end
  local pitch, yaw = math.rad(r.x), math.rad(r.z)
  return plain(c), { x = -math.sin(yaw) * math.cos(pitch), y = math.cos(yaw) * math.cos(pitch), z = math.sin(pitch) }
end

-- The type of an entity, with the natives that read the entity itself.
local function entityType(e)
  if nat("isEntityAPed", e) then return "ped" end
  if nat("isEntityAVehicle", e) then return "vehicle" end
  if nat("isEntityAnObject", e) then return "object" end
  return nil
end

-- MODELS. getEntityModel reads the entity's archetype without checking it:
-- on an entity whose archetype is missing (some of what a raycast hits), the
-- GAME CRASHES, and doesEntityExist does not protect (LS:MP doc, "One native
-- can crash the game"). That was the crash of the placement mode. So the
-- model of an aimed entity comes from:
--   * a networked entity: created from a model, safe;
--   * else the LS:MP picker (lsmp.selection), which reads the model from the
--     drawn image. RLX holds it at the screen center while something aims,
--     and lets it go 1 s after.
-- Known models are remembered per handle (Place.center uses them).
local known, knownCount = {}, 0
local function keep(e, m)
  if known[e] then return end
  knownCount = knownCount + 1
  if knownCount > 512 then known, knownCount = {}, 1 end
  known[e] = m
end
local picker = { on = false, lastUse = 0, failed = false }

local function holdPicker()
  picker.lastUse = lsmp.nowMs()
  if picker.on or picker.failed then return picker.on end
  local ok = pcall(function()
    lsmp.selection.setEnabled(true)
    lsmp.selection.setPoint({ x = 0.5, y = 0.5 })
  end)
  picker.on, picker.failed = ok, not ok
  if ok then
    lsmp.createThread(function()
      while picker.on and lsmp.nowMs() - picker.lastUse < 1000 do lsmp.wait(250) end
      pcall(function() lsmp.selection.setEnabled(false) end)
      picker.on = false
    end)
  end
  return ok
end

function Place.modelOf(e, netId)
  if not e or e == 0 then return nil end
  if known[e] then return known[e] end
  local m
  if netId then
    m = nat("getEntityModel", e)
  elseif holdPicker() then
    local ok, s = pcall(function() return lsmp.selection.get() end)
    if ok and type(s) == "table" and s.valid and s.entity == e and s.model and s.model ~= 0 then m = s.model end
  end
  if m and m ~= 0 then keep(e, m) end
  return m
end

-- opts = { ignore = handle (default: the player), types = { "vehicle", "object" },
--          entity = false (only the position: no entity, type, model) }
function Place.raycast(maxDistance, opts)
  opts = type(opts) == "table" and opts or {}
  maxDistance = Util.clamp(Util.toNumber(maxDistance) or 10.0, 0.5, 1000.0)
  local from, dir = camera()
  if not from then return { hit = false } end
  local to = { x = from.x + dir.x * maxDistance, y = from.y + dir.y * maxDistance, z = from.z + dir.z * maxDistance }
  local ok, hit = pcall(lsmp.raycast, from, to, { ignore = opts.ignore or playerPedId() })
  if not ok or type(hit) ~= "table" or not hit.hit then return { hit = false, from = from, direction = dir } end
  local out = { hit = true, position = plain(hit.position), normal = plain(hit.normal), from = from, direction = dir,
    distance = Util.isVec(hit.position) and Util.distance(from, hit.position) or nil }
  local e = hit.entity
  if opts.entity ~= false and e and e ~= 0 then
    local t = entityType(e)
    local wanted = true
    if type(opts.types) == "table" then
      wanted = false
      for _, w in ipairs(opts.types) do if w == t then wanted = true end end
    end
    if wanted then
      local okN, id = pcall(lsmp.getNetIdFromEntity, e)
      out.entity, out.type = e, t
      out.netId = okN and id or nil
      out.model = Place.modelOf(e, out.netId)
    end
  end
  return out
end

-- The middle of an entity's model in the world (a door's center, not its
-- hinge). model: when the caller knows it (else a known or networked one;
-- without a model, the entity's origin).
function Place.center(entity, model)
  if not entity or entity == 0 or not nat("doesEntityExist", entity) then return nil end
  if not model then
    local okN, id = pcall(lsmp.getNetIdFromEntity, entity)
    model = Place.modelOf(entity, okN and id or nil)
  end
  local mn, mx
  if model then mn, mx = nat("getModelDimensions", model) end
  if not Util.isVec(mn) or not Util.isVec(mx) then return plain(nat("getEntityCoords", entity, false)) end
  return plain(nat("getOffsetFromEntityInWorldCoords", entity, (mn.x + mx.x) / 2, (mn.y + mx.y) / 2, (mn.z + mx.z) / 2))
end

---------------------------------------------------------------------------
-- Placement mode
---------------------------------------------------------------------------

-- Local objects cannot be deleted under LS:MP (DELETE_OBJECT reads a pointer
-- LS:MP treats as an output): a ghost is hidden and reused for the same model.
local pool = {}

-- Config.TracePlacement: each step is written in the server console, so the
-- last line says where the game stopped if it crashes.
local function trace(step)
  if Config.TracePlacement then pcall(lsmp.emitServer, "rlx:placeTrace", tostring(step):sub(1, 80)) end
end

-- The same steps as the LS:MP map editor (proven in game): created away from
-- the player, frozen, no collision; then only moved with
-- setEntityCoordsNoOffset + setEntityRotation. No placeObjectOnGroundProperly
-- nor setEntityCoords on it: with them the game crashed (null read).
local function ghostFor(hash, at)
  local list = pool[hash]
  local h = list and table.remove(list)
  if h and nat("doesEntityExist", h) then
    nat("setEntityCoordsNoOffset", h, at.x, at.y, at.z, false, false, false)
    return h
  end
  if not Game.requestModel(hash, 5000) then return nil end
  trace("model loaded, createObject")
  h = nat("createObject", hash, at.x, at.y, at.z, false, false, false)
  trace("createObject -> " .. tostring(h))
  nat("setModelAsNoLongerNeeded", hash)
  if not h or h == 0 then return nil end
  nat("freezeEntityPosition", h, true)
  return h
end

-- How far the model's origin stands above its lowest point.
local function bottomOffset(hash)
  local mn = nat("getModelDimensions", hash)
  return Util.isVec(mn) and -mn.z or 0.0
end

local function releaseGhost(h, hash)
  if not h or not nat("doesEntityExist", h) then return end
  pcall(function() lsmp.outline.hideEntity(h) end)
  nat("resetEntityAlpha", h)
  nat("deleteObject", h)
  if not nat("doesEntityExist", h) then return end
  nat("setEntityVisible", h, false, false)
  nat("setEntityCollision", h, false, false)
  nat("freezeEntityPosition", h, true)
  local p = nat("getEntityCoords", h, false)
  if Util.isVec(p) then nat("setEntityCoordsNoOffset", h, p.x, p.y, -180.0, false, false, false) end
  pool[hash] = pool[hash] or {}
  table.insert(pool[hash], h)
end

-- Controls the game must not use while placing (weapon wheel, attack, aim, cover...).
local BLOCK = { 14, 15, 16, 17, 24, 25, 37, 44, 45, 140, 141, 142, 257, 263, 10, 11, 38, 177, 199, 200, 202 }

local function run(model, opts)
  opts = type(opts) == "table" and opts or {}
  local hash = type(model) == "string" and nat("getHashKey", model) or Util.toInt(model)
  if not hash or hash == 0 then return nil, "model expected" end
  local maxDistance = Util.clamp(Util.toNumber(opts.maxDistance) or 8.0, 1.0, 50.0)
  local step = Util.clamp(Util.toNumber(opts.rotateStep) or 5.0, 0.5, 90.0)
  local me = nat("getEntityCoords", playerPedId(), true)
  if not Util.isVec(me) then return nil, "no player" end
  -- Born 3 m in front, hidden: never inside the player.
  local fwd = nat("getEntityForwardVector", playerPedId())
  local fx, fy = Util.isVec(fwd) and fwd.x or 0.0, Util.isVec(fwd) and fwd.y or 1.0
  trace("start " .. tostring(model) .. " hash " .. tostring(hash))
  local ghost = ghostFor(hash, { x = me.x + fx * 3.0, y = me.y + fy * 3.0, z = me.z })
  if not ghost then trace("model not found"); return nil, "model not found" end
  trace("ghost created " .. tostring(ghost))
  nat("setEntityVisible", ghost, true, false)
  nat("setEntityCollision", ghost, false, false)
  nat("setEntityAlpha", ghost, 175, false)
  local bottom = opts.ground ~= false and bottomOffset(hash) or 0.0
  local heading = Util.toNumber(opts.heading) or (nat("getEntityHeading", playerPedId()) or 0.0)
  local lift = 0.0
  local hints = { { keys = { 38 }, label = L("place_confirm") }, { keys = { "wheel" }, label = L("place_rotate") } }
  if opts.height ~= false then hints[#hints + 1] = { keys = { 10, 11 }, label = L("place_height") } end
  hints[#hints + 1] = { keys = { 177 }, label = L("place_cancel") }
  trace("ghost ready, bottom " .. tostring(bottom))
  Client.showKeyHints(hints)
  trace("key hints shown")
  local result, valid, color, shown, spot = nil, false, nil, true, nil
  local frames = 0
  while true do
    lsmp.wait(0)
    frames = frames + 1
    if frames <= 3 then trace("frame " .. frames) end
    if not nat("doesEntityExist", ghost) then break end
    for _, c in ipairs(BLOCK) do nat("disableControlAction", 0, c, true) end
    if Client.dead or nat("isDisabledControlJustPressed", 0, 177) or nat("isDisabledControlJustPressed", 0, 202)
      or nat("isDisabledControlJustPressed", 0, 200) or nat("isDisabledControlJustPressed", 0, 25) then break end
    local fast = nat("isControlPressed", 0, 21) and 9 or 1
    if nat("isDisabledControlJustPressed", 0, 14) or nat("isDisabledControlJustPressed", 0, 16) then heading = heading - step * fast end
    if nat("isDisabledControlJustPressed", 0, 15) or nat("isDisabledControlJustPressed", 0, 17) then heading = heading + step * fast end
    heading = heading % 360
    if opts.height ~= false then
      if nat("isDisabledControlPressed", 0, 10) then lift = math.min(lift + 0.01, 3.0) end
      if nat("isDisabledControlPressed", 0, 11) then lift = math.max(lift - 0.01, -3.0) end
    end
    local hit = Place.raycast(maxDistance + 6.0, { ignore = ghost, entity = false })
    local pos = hit.hit and hit.position or nil
    me = nat("getEntityCoords", playerPedId(), true)
    valid = pos ~= nil and Util.distance(me, pos) <= maxDistance
    if pos then
      -- The origin, so that the bottom of the model touches the aimed point.
      spot = { x = pos.x, y = pos.y, z = pos.z + bottom + lift }
      nat("setEntityCoordsNoOffset", ghost, spot.x, spot.y, spot.z, false, false, false)
      nat("setEntityRotation", ghost, 0.0, 0.0, heading + 0.0, 2, false)
    else
      spot = nil
    end
    if (pos ~= nil) ~= shown then
      shown = pos ~= nil
      nat("setEntityVisible", ghost, shown, false)
    end
    local want = valid and "#3ddc84" or "#ff4d4d"
    if want ~= color then
      color = want
      if frames <= 3 then trace("outline " .. want) end
      pcall(function() lsmp.outline.showEntity(ghost, { color = want, width = 3 }) end)
    end
    if valid and spot and (nat("isDisabledControlJustPressed", 0, 38) or nat("isDisabledControlJustPressed", 0, 24) or nat("isDisabledControlJustPressed", 0, 201)) then
      result = { model = model, coords = spot, heading = heading, rotation = { x = 0.0, y = 0.0, z = heading }, noOffset = true }
      break
    end
  end
  Client.showKeyHints(nil)
  trace(result and "placed" or "cancelled")
  releaseGhost(ghost, hash)
  trace("ghost released")
  return result
end

-- opts = { maxDistance = 8, heading, rotateStep = 5, height = true (PgUp / PgDn),
--          ground = true (laid on the ground) }
-- Returns { model, coords, heading, rotation, noOffset = true } or nil (cancelled).
-- The work runs in a thread of rlx itself (like the LS:MP map editor), not in
-- the caller's request: creating objects outside a script thread of the
-- resource is what crashed the game.
function Place.object(model, opts)
  if Place.active then return nil, "already placing" end
  Place.active = true
  local done, r1, r2 = false, nil, nil
  lsmp.createThread(function()
    local ok, a, b = pcall(run, model, opts)
    if not ok then
      lsmp.warn("[RLX] placement: " .. tostring(a))
      pcall(Client.showKeyHints, nil)
      a, b = nil, "error"
    end
    r1, r2, done = a, b, true
  end)
  while not done do lsmp.wait(0) end
  Place.active = false
  return r1, r2
end

---------------------------------------------------------------------------
-- Props (server/props.lua): each client freezes them and makes them
-- unbreakable on its own side, as soon as they stream in. Without this a
-- car breaks a barrier (frozen on the server or not, the game fragments it).
---------------------------------------------------------------------------

local function protectProp(netId, flags)
  if type(flags) ~= "table" then return end
  local ok, h = pcall(lsmp.getEntityFromNetId, netId)
  if not ok or not h or h == 0 then return end
  local frozen, solid = flags.frozen ~= false, flags.breakable ~= true
  nat("freezeEntityPosition", h, frozen)
  nat("setEntityDynamic", h, not frozen)
  nat("setEntityInvincible", h, solid)
  nat("setEntityCanBeDamaged", h, not solid)
  nat("setDisableBreaking", h, solid)
  nat("setDisableFragDamage", h, solid)
  -- The turn chosen when it was placed (the game may give the model its own).
  local r = flags.rot
  if type(r) == "table" and tonumber(r.z) then nat("setEntityRotation", h, (tonumber(r.x) or 0) + 0.0, (tonumber(r.y) or 0) + 0.0, tonumber(r.z) + 0.0, 2, true) end
end

local function propFlags(netId)
  local ok, f = pcall(lsmp.getEntityMeta, netId, "rlx:propFlags")
  return ok and type(f) == "table" and f or nil
end

lsmp.on("entityStreamIn", function(netId)
  local f = propFlags(netId)
  if f then protectProp(netId, f) end
end)
lsmp.on("metaChange", function(_, netId, _, value)
  if type(value) == "table" then protectProp(netId, value) end
end, { scope = "entity", key = "rlx:propFlags" })
-- Already around when this client (re)starts.
lsmp.createThread(function()
  lsmp.wait(1000)
  local res = lsmp.callServer("rlx:propEntities")
  if type(res) == "table" and res.ok and type(res.data) == "table" then
    for _, e in ipairs(res.data.list or {}) do protectProp(e.netId, e) end
  end
end)