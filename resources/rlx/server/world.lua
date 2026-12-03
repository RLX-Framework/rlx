-- RLX (server): instances (LS:MP dimensions) and protected states.
--
-- Instances: a private copy of the world (an apartment, a race, a job
-- interior). RLX hands out free dimensions so two resources never share one.
--   local id = RLX.CreateInstance({ population = false, temporary = true })
--   RLX.SetPlayerInstance(source, id)   -- with their vehicle
--   RLX.LeaveInstance(source)           -- back to the normal world (0)
--
-- Protected states: LS:MP lets a client write its own player's meta and the
-- meta of the entities it simulates. Keys starting with "rlx:" (job, plate,
-- vehicle props...) and those protected with RLX.ProtectState(prefix) are
-- server-only: a client write is undone at once and logged.

Instances = { list = {}, nextId = Config.InstanceFirstDimension or 1000 }
StateGuard = { prefixes = { "rlx:" }, shadow = { player = {}, entity = {} } }

---------------------------------------------------------------------------
-- Instances
---------------------------------------------------------------------------

local MAX_DIM = 65535

local function freeDimension()
  for _ = 1, MAX_DIM do
    local d = Instances.nextId
    Instances.nextId = d + 1
    if Instances.nextId > MAX_DIM then Instances.nextId = Config.InstanceFirstDimension or 1000 end
    if not Instances.list[d] and #(lsmp.getPlayersInDimension(d) or {}) == 0 then return d end
  end
  return nil
end

-- opts = { name, population (false: no traffic nor pedestrians), clientEntities,
-- temporary (deleted when the last player leaves), dimension (a fixed one) }.
function Instances.create(opts, owner)
  opts = type(opts) == "table" and opts or {}
  local d = Util.toInt(opts.dimension)
  if d then
    if d < 1 or d > MAX_DIM then return nil, "dimension 1..65535" end
    if Instances.list[d] then return d end
  else
    d = freeDimension()
    if not d then return nil, "no free dimension" end
  end
  Instances.list[d] = { id = d, name = opts.name and tostring(opts.name) or nil, owner = owner, temporary = opts.temporary == true, created = lsmp.nowMs() }
  if opts.population == false and Util.api("setDimensionPopulation") then pcall(lsmp.setDimensionPopulation, d, false) end
  if opts.clientEntities == false and Util.api("setDimensionClientEntities") then pcall(lsmp.setDimensionClientEntities, d, false) end
  lsmp.emit("rlx:instanceCreated", d, Util.deepCopy(Instances.list[d]))
  return d
end

function Instances.get(id)
  local i = Instances.list[Util.toInt(id) or -1]
  if not i then return nil end
  local out = Util.deepCopy(i)
  out.players = lsmp.getPlayersInDimension(i.id) or {}
  return out
end

function Instances.all()
  local out = {}
  for id in pairs(Instances.list) do out[#out + 1] = Instances.get(id) end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- Moves a player (and the vehicle they drive) into a dimension.
function Instances.move(src, dim, withVehicle)
  src = Util.toInt(src)
  if not src or not lsmp.playerExists(src) then return false end
  local from = lsmp.getPlayerDimension(src)
  if from == dim then return true end
  local hooked, why = Hooks.run("setInstance", { source = src, dimension = dim, withVehicle = withVehicle ~= false }, { "dimension" })
  if not hooked then return false, why or E("refused") end
  withVehicle = hooked.withVehicle
  local ped = lsmp.getPlayerPed(src)
  local car = withVehicle ~= false and ped and lsmp.getVehiclePedIsIn(ped) or nil
  local seat = car and Util.api("getPedInVehicleSeat")
  if seat then
    local okS, driver = pcall(seat, car, -1)
    if okS and driver ~= ped then car = nil end
  end
  if not lsmp.setPlayerDimension(src, dim) then return false end
  if car then pcall(lsmp.setEntityDimension, car, dim) end
  lsmp.emit("rlx:instanceChanged", src, dim, from)
  lsmp.emitClient(src, "rlx:instanceChanged", dim, from)
  return true
end

function Instances.setPlayer(src, id, withVehicle)
  id = Util.toInt(id)
  if id == nil or id == 0 then return Instances.leave(src, withVehicle) end
  if not Instances.list[id] then return false, "unknown instance" end
  return Instances.move(src, id, withVehicle)
end

function Instances.leave(src, withVehicle) return Instances.move(src, 0, withVehicle) end

-- Everyone inside goes back to the normal world.
function Instances.delete(id)
  id = Util.toInt(id)
  local i = id and Instances.list[id]
  if not i then return false end
  for _, p in ipairs(lsmp.getPlayersInDimension(id) or {}) do Instances.move(p, 0) end
  Instances.list[id] = nil
  if Util.api("setDimensionPopulation") then pcall(lsmp.setDimensionPopulation, id, true) end
  if Util.api("setDimensionClientEntities") then pcall(lsmp.setDimensionClientEntities, id, true) end
  lsmp.emit("rlx:instanceDeleted", id)
  return true
end

-- A temporary instance disappears once empty; a resource's instances go with it.
lsmp.createThread(function()
  while true do
    lsmp.wait(5000)
    for id, i in pairs(Instances.list) do
      if i.temporary and lsmp.nowMs() - i.created > 5000 and #(lsmp.getPlayersInDimension(id) or {}) == 0 then Instances.delete(id) end
    end
  end
end)
lsmp.on("resourceStop", function(name)
  if name == "rlx" then return end
  for id, i in pairs(Instances.list) do if i.owner == name then Instances.delete(id) end end
end)

---------------------------------------------------------------------------
-- Protected states
---------------------------------------------------------------------------

function StateGuard.protect(prefix)
  if type(prefix) ~= "string" or prefix == "" then return false end
  for _, p in ipairs(StateGuard.prefixes) do if p == prefix then return true end end
  StateGuard.prefixes[#StateGuard.prefixes + 1] = prefix
  return true
end

function StateGuard.isProtected(key)
  if type(key) ~= "string" then return false end
  for _, p in ipairs(StateGuard.prefixes) do
    if key:sub(1, #p) == p then return true end
  end
  return false
end

local warned = {}
lsmp.on("metaChange", function(scope, target, key, value, source)
  if scope == "global" or target == nil or not StateGuard.isProtected(key) then return end
  local book = StateGuard.shadow[scope]
  if not book then return end
  if source == nil or source == lsmp.null then
    -- A server write: the reference value.
    book[target] = book[target] or {}
    if value == lsmp.null then value = nil end
    book[target][key] = value
    return
  end
  -- A client wrote a server-only key: put the server's value back.
  local keep = book[target] and book[target][key]
  if scope == "player" then pcall(lsmp.setPlayerMeta, target, key, keep) else pcall(lsmp.setEntityMeta, target, key, keep) end
  local k = tostring(source) .. ":" .. key
  if not warned[k] then
    warned[k] = true
    lsmp.warn(("[RLX] player #%s tried to write the protected state %s (%s %s): undone"):format(tostring(source), key, scope, tostring(target)))
    if Logs and Logs.write then Logs.write("security", "Protected state", ("#%s -> %s %s %s"):format(tostring(source), scope, tostring(target), key), "warning") end
  end
end)

-- rlx (re)starts while players and vehicles exist: the framework's values
-- already in place become the reference (a reload must not lose a plate).
local KNOWN = { player = { "rlx:job", "rlx:gang", "rlx:name" }, entity = { "rlx:plate", "rlx:props", "rlx:damage", "rlx:fuel", "rlx:locked" } }
lsmp.createThread(function()
  for _, src in ipairs(lsmp.getPlayers() or {}) do
    for _, key in ipairs(KNOWN.player) do
      local v = lsmp.getPlayerMeta(src, key)
      if v ~= nil and v ~= lsmp.null then
        StateGuard.shadow.player[src] = StateGuard.shadow.player[src] or {}
        StateGuard.shadow.player[src][key] = v
      end
    end
  end
  local list = Util.api("getEntities")
  local ok, ents = false, nil
  if list then ok, ents = pcall(list, { types = { "vehicle" } }) end
  for _, netId in ipairs(ok and ents or {}) do
    for _, key in ipairs(KNOWN.entity) do
      local v = lsmp.getEntityMeta(netId, key)
      if v ~= nil and v ~= lsmp.null then
        StateGuard.shadow.entity[netId] = StateGuard.shadow.entity[netId] or {}
        StateGuard.shadow.entity[netId][key] = v
      end
    end
  end
end)

lsmp.on("playerLeave", function(id)
  StateGuard.shadow.player[id] = nil
  for k in pairs(warned) do if k:sub(1, #tostring(id) + 1) == tostring(id) .. ":" then warned[k] = nil end end
end)

-- Deleted entities: their copies go too.
lsmp.createThread(function()
  while true do
    lsmp.wait(60000)
    for netId in pairs(StateGuard.shadow.entity) do
      if not lsmp.entityExists(netId) then StateGuard.shadow.entity[netId] = nil end
    end
  end
end)
