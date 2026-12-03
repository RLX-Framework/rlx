-- RLX (server): NPCs (peds) placed by the server for every player.
--
-- A persistent NPC: created by the server, kept (lifePolicy "keep"), put back
-- if something deletes it. Its behavior is an LS:MP **AI intent**: an order
-- kept by the server and applied again by every player who simulates the ped
-- in turn, so a guard keeps guarding and a walker keeps walking when players
-- come and go. A shopkeeper, a guard, a gang member on a corner, a receptionist.
--
--   RLX.AddPed({ model = "s_m_m_doctor_01", coords = { x, y, z }, heading = 90,
--     behavior = "idle",        -- idle, wander, guard, follow, flee, combat, none, or:
--     scenario = "WORLD_HUMAN_CLIPBOARD",               -- a GTA scenario in place
--     anim = { dict = "amb@...", clip = "base", flag = 1 },  -- or a looped animation
--     radius = 10.0,            -- wander / guard radius
--     invincible = true, frozen = true, calm = true,    -- calm: ignores gunshots, shoves
--     weapon = "WEAPON_PISTOL", accuracy = 50, hatesPlayers = false,
--     dimension = 0, data = { ... } })
--   RLX.UpdatePed(id, changes)   RLX.RemovePed(id)   RLX.GetPed(id)   RLX.GetPeds(resource)
--   RLX.GetPedFromEntity(netId)  RLX.PlayPedAnim(id, dict, clip, opts)  RLX.PedSay? (use sounds)
--
-- On the entity: state "rlx:ped" = the id. The peds of a resource go with it.

Peds = { list = {}, auto = 0, byNet = {} }

local MAX_PEDS = 300
local BEHAVIORS = { idle = true, wander = true, guard = true, follow = true, flee = true, combat = true, none = true, custom = true }

local function call(name, ...)
  local f = Util.api(name)
  if not f then return false end
  local ok, r = pcall(f, ...)
  return ok and r
end

local function look(def, into)
  into = into or {}
  if def.coords ~= nil then into.coords = Util.vec(def.coords) end
  if def.heading ~= nil then into.heading = ((Util.toNumber(def.heading) or 0) % 360) + 0.0 end
  if def.behavior ~= nil then into.behavior = BEHAVIORS[def.behavior] and def.behavior or "idle" end
  if def.scenario ~= nil then into.scenario = type(def.scenario) == "string" and def.scenario:sub(1, 64) or nil end
  if def.anim ~= nil then
    into.anim = type(def.anim) == "table" and type(def.anim.dict) == "string" and type(def.anim.clip) == "string"
      and { dict = def.anim.dict:sub(1, 64), clip = def.anim.clip:sub(1, 64), flag = Util.toInt(def.anim.flag) or 1 } or nil
  end
  for _, k in ipairs({ "invincible", "frozen", "calm", "hatesPlayers", "run" }) do
    if def[k] ~= nil then into[k] = def[k] == true end
  end
  if def.radius ~= nil then into.radius = Util.clamp(Util.toNumber(def.radius) or 10.0, 0.5, 500.0) end
  if def.accuracy ~= nil then into.accuracy = Util.clamp(Util.toInt(def.accuracy) or 50, 0, 100) end
  if def.weapon ~= nil then into.weapon = type(def.weapon) == "string" and def.weapon:upper():sub(1, 48) or nil end
  if def.target ~= nil then into.target = Util.toInt(def.target) or (def.target == "nearestPlayer" and "nearestPlayer") or nil end
  if def.dimension ~= nil then into.dimension = Util.toInt(def.dimension) end
  if def.data ~= nil then into.data = Util.deepCopy(def.data) end
  return into
end

-- What each client applies to the ped: invincible, frozen, calm, its animation.
function Peds.flags(p)
  return { invincible = p.invincible ~= false, frozen = p.frozen == true, calm = p.calm ~= false,
    scenario = p.scenario, anim = p.anim, heading = p.heading or 0.0, weapon = p.weapon }
end

local function intentOf(p)
  -- An animation or a scenario: our client script plays it (intent "custom").
  local kind = (p.scenario or p.anim) and "custom" or (p.behavior or "idle")
  local i = { type = kind, position = p.coords, keepTask = true, mission = true }
  if p.radius then i.radius = p.radius end
  if p.accuracy then i.accuracy = p.accuracy end
  if p.hatesPlayers then i.hatesPlayers = true end
  if p.run then i.run = true end
  if p.target and (kind == "follow" or kind == "flee" or kind == "combat") then i.target = p.target end
  return i
end

local function spawn(p)
  local ok, netId, err = pcall(lsmp.createEntity, "ped", p.model, p.coords, { lifePolicy = "keep", dimension = p.dimension or 0, heading = p.heading or 0.0 })
  if not ok or not netId then return nil, tostring(ok and (err or lsmp.getLastError()) or netId) end
  call("setEntityHeading", netId, p.heading or 0.0)
  if p.frozen then call("setEntityFrozen", netId, true) end
  call("setEntityIntent", netId, intentOf(p))
  pcall(lsmp.setEntityMeta, netId, "rlx:ped", p.id)
  pcall(lsmp.setEntityMeta, netId, "rlx:pedFlags", Peds.flags(p))
  p.netId = netId
  Peds.byNet[netId] = p.id
  return netId
end

local function despawn(p)
  if p.netId then
    Peds.byNet[p.netId] = nil
    if lsmp.entityExists(p.netId) then pcall(lsmp.deleteEntity, p.netId) end
    p.netId = nil
  end
end

function Peds.add(def, owner)
  if type(def) ~= "table" then return nil, "ped definition expected" end
  local m = def.model
  if type(m) ~= "string" or m == "" or #m > 64 then m = Util.toInt(def.model) end
  if not m then return nil, "model expected" end
  local id = def.id ~= nil and tostring(def.id) or nil
  if not id then Peds.auto = Peds.auto + 1; id = tostring(owner) .. "_ped" .. Peds.auto end
  if not id:match("^[%w_%-%.:]+$") or #id > 64 then return nil, "invalid id" end
  local p = look(def, { id = id, owner = owner, model = m, behavior = "idle", invincible = true, calm = true })
  if not p.coords then return nil, "coords expected" end
  local old = Peds.list[id]
  if old and owner and old.owner ~= owner and owner ~= "rlx" then return nil, "ped of another resource" end
  if old then despawn(old) else
    local n = 0
    for _ in pairs(Peds.list) do n = n + 1 end
    if n >= MAX_PEDS then return nil, "too many peds (" .. MAX_PEDS .. ")" end
  end
  local netId, err = spawn(p)
  if not netId then return nil, "ped not created: " .. id .. ": " .. tostring(err) end
  Peds.list[id] = p
  lsmp.emit("rlx:pedAdded", id, Util.deepCopy(p))
  return id, netId
end

function Peds.update(id, changes, owner)
  local p = Peds.list[tostring(id)]
  if not p then return false, "unknown ped" end
  if owner and p.owner ~= owner and owner ~= "rlx" then return false, "ped of another resource" end
  if type(changes) ~= "table" then return false, "changes expected" end
  local dim = p.dimension
  look(changes, p)
  if changes.anim ~= nil and changes.scenario == nil then p.scenario = nil end
  if changes.scenario ~= nil and changes.anim == nil then p.anim = nil end
  if not p.netId or not lsmp.entityExists(p.netId) or p.dimension ~= dim then
    despawn(p)
    return spawn(p) ~= nil
  end
  if changes.coords ~= nil then call("setEntityCoords", p.netId, p.coords, {}) end
  if changes.heading ~= nil then call("setEntityHeading", p.netId, p.heading) end
  if changes.frozen ~= nil then call("setEntityFrozen", p.netId, p.frozen == true) end
  call("setEntityIntent", p.netId, intentOf(p))
  pcall(lsmp.setEntityMeta, p.netId, "rlx:pedFlags", Peds.flags(p))
  return true
end

function Peds.remove(id, owner)
  id = tostring(id)
  local p = Peds.list[id]
  if not p then return false end
  if owner and p.owner ~= owner and owner ~= "rlx" then return false, "ped of another resource" end
  Peds.list[id] = nil
  despawn(p)
  lsmp.emit("rlx:pedRemoved", id)
  return true
end

function Peds.get(id) local p = Peds.list[tostring(id)]; return p and Util.deepCopy(p) or nil end
function Peds.fromEntity(netId) return Peds.byNet[Util.toInt(netId) or -1] end

function Peds.all(owner)
  local out = {}
  for _, p in pairs(Peds.list) do if owner == nil or p.owner == owner then out[#out + 1] = Util.deepCopy(p) end end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- An animation for a moment (then back to its own): the server task (every
-- client sees it), RLX.PlayPedAnim(id, "mp_common", "givetake1_a", { duration = 2000 }).
function Peds.playAnim(id, dict, clip, opts)
  local p = Peds.list[tostring(id)]
  if not p or not p.netId or type(dict) ~= "string" or type(clip) ~= "string" then return false end
  opts = type(opts) == "table" and opts or {}
  return call("taskPlayAnim", p.netId, dict, clip, { flag = Util.toInt(opts.flag) or 48, duration = Util.toInt(opts.duration) or 2000 }) == true
end

lsmp.on("resourceStop", function(name)
  if name == "rlx" then
    for _, p in pairs(Peds.list) do despawn(p) end
    return
  end
  for id, p in pairs(Peds.list) do if p.owner == name then Peds.remove(id) end end
end)

-- Deleted or killed by something else: back after a while (at once after a
-- resurrection, which clears the area: see client/death.lua).
function Peds.restore()
  local n = 0
  for _, p in pairs(Peds.list) do
    if not p.netId or not lsmp.entityExists(p.netId) then
      if p.netId then Peds.byNet[p.netId] = nil; p.netId = nil end
      spawn(p)
      n = n + 1
    end
  end
  return n
end

lsmp.createThread(function()
  while true do
    lsmp.wait(15000)
    if Modules.on("peds") then Peds.restore() end
  end
end)
