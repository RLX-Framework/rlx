-- RLX : coffres (module stashes), table rlx_stashes.
--
-- A stash = an id ("society:police", "trunk:12ABC345",
-- "house:12"...), a label, a max weight and item stacks
-- (like the player's inventory). Three kinds come by themselves
-- (Config.Stashes) :
--   society:<job>      a company's stash, for its employees;
--   trunk:<plate>      the trunk of an owned vehicle, next to it;
--   glovebox:<plate>   its glovebox, sitting inside.
-- The others are created by resources: RLX.RegisterStash(id, def) with
--   def = { label, maxWeight, job = "police" | { police = 2, ambulance = 0 },
--           gang = ..., owner = citizenid, coords = {x,y,z}, radius = 3.0,
--           temporary = true (never saved) }.
-- The "openStash" hook can refuse the opening (locks, keys...).
-- The content is in memory (immediate) and saved with everything that changed
-- at the same time (server/store.lua).

Stashes = { defs = {}, data = {}, viewers = {}, viewing = {} }

local function enabled() return Modules.on("stashes") end
local cfg = function() return Config.Stashes or {} end

DB.SQL.stash_get = "SELECT items FROM rlx_stashes WHERE id = ?"
DB.SQL.stash_save = "INSERT INTO rlx_stashes (id, items, updated) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE items = VALUES(items), updated = VALUES(updated)"
DB.SQL.stash_delete = "DELETE FROM rlx_stashes WHERE id = ?"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_stashes (
    id VARCHAR(96) NOT NULL PRIMARY KEY,
    items MEDIUMTEXT NOT NULL,
    updated BIGINT NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

local function itemDef(name) return Registry.items[name] end

local function validId(id)
  return type(id) == "string" and #id >= 1 and #id <= 96 and id:match("^[%w_%-:%.]+$") ~= nil
end

---------------------------------------------------------------------------
-- Definitions
---------------------------------------------------------------------------

local function cleanAccess(v)
  if type(v) == "string" then return { [v] = 0 } end
  if type(v) ~= "table" then return nil end
  local out = {}
  for name, grade in pairs(v) do
    if type(name) == "string" then out[name] = Util.toInt(grade) or 0
    elseif type(grade) == "string" then out[grade] = 0 end
  end
  return next(out) and out or nil
end

function Stashes.register(id, def, resource)
  if not enabled() then return false, "stashes module disabled" end
  if not validId(id) then return false, "invalid stash id" end
  def = type(def) == "table" and def or {}
  local coords = def.coords and Util.vec(def.coords) or nil
  if def.coords and not coords then return false, "invalid coords" end
  Stashes.defs[id] = {
    id = id,
    label = tostring(def.label or id):sub(1, 64),
    maxWeight = math.max(0, Util.toInt(def.maxWeight) or cfg().defaultMaxWeight or 100000),
    job = cleanAccess(def.job),
    gang = cleanAccess(def.gang),
    owner = type(def.owner) == "string" and def.owner or nil,
    coords = coords,
    radius = Util.toNumber(def.radius) or 3.0,
    temporary = def.temporary == true,
    keep = resource == "rlx" and def.keep == true or nil,
    resource = resource,
  }
  return true
end

-- The definition of a stash, including those that come by themselves.
function Stashes.def(id)
  if not validId(id) then return nil end
  local d = Stashes.defs[id]
  if d then return d end
  local kind, rest = id:match("^(%w+):(.+)$")
  local c = cfg()
  if kind == "society" and c.societies and c.societies.enabled and Registry.jobs[rest] and Registry.jobs[rest].society then
    return { id = id, label = L("stash_society", Registry.jobs[rest].label), maxWeight = c.societies.maxWeight or 500000,
      job = { [rest] = c.societies.minGrade or 0 }, radius = 3.0, auto = "society" }
  elseif kind == "trunk" and c.trunks and c.trunks.enabled then
    return { id = id, label = L("stash_trunk", rest), maxWeight = c.trunks.maxWeight or 60000, plate = rest, auto = "trunk" }
  elseif kind == "glovebox" and c.gloveboxes and c.gloveboxes.enabled then
    return { id = id, label = L("stash_glovebox", rest), maxWeight = c.gloveboxes.maxWeight or 8000, plate = rest, auto = "glovebox" }
  elseif kind == "property" and Properties and Properties.list[rest] and Modules.on("properties") then
    local pc = Config.Properties or {}
    return { id = id, label = L("stash_property", Properties.list[rest].label), maxWeight = pc.stashWeight or 150000,
      property = rest, auto = "property" }
  elseif (kind == "vtrunk" or kind == "vglovebox") and c.trunks and c.trunks.anyVehicle and Util.toInt(rest) then
    -- A vehicle that belongs to nobody: temporary stash, emptied when the vehicle disappears.
    local trunk = kind == "vtrunk"
    if not trunk and not (c.gloveboxes and c.gloveboxes.enabled) then return nil end
    return { id = id, label = trunk and L("stash_vtrunk") or L("stash_vglovebox"),
      maxWeight = trunk and (c.trunks.maxWeight or 60000) or (c.gloveboxes.maxWeight or 8000),
      netId = Util.toInt(rest), auto = trunk and "vtrunk" or "vglovebox", temporary = true }
  end
  return nil
end

-- Temporary stashes: does their vehicle still exist (same model)?
local function tempAlive(id, d)
  local def = Stashes.def(id)
  if not def or not def.netId then return true end
  if not lsmp.entityExists(def.netId) or lsmp.getEntityType(def.netId) ~= "vehicle" then return false end
  return d.model == nil or d.model == lsmp.getEntityModel(def.netId)
end

---------------------------------------------------------------------------
-- Content
---------------------------------------------------------------------------

-- Loads the content (waits for the database the first time).
local function load(id)
  local d = Stashes.data[id]
  -- A netId reused by another vehicle: the old temporary stash disappears.
  if d and not tempAlive(id, d) then Stashes.data[id] = nil; d = nil end
  if d then return d end
  local items = {}
  local def = Stashes.def(id)
  if def and def.netId then
    d = { items = items, model = lsmp.entityExists(def.netId) and lsmp.getEntityModel(def.netId) or nil }
    Stashes.data[id] = d
    return d
  end
  if not (def and def.temporary) then
    local rows, err = DB.run("stash_get", { id })
    if not rows then return nil, err end
    if rows[1] then
      for _, st in ipairs(DB.decode(rows[1].items, {}) or {}) do
        local n = Util.toInt(st.count)
        if type(st.name) == "string" and n and n > 0 then
          items[#items + 1] = { name = st.name, count = n, metadata = type(st.metadata) == "table" and st.metadata or nil, id = st.id, o = st.o }
        end
      end
    end
  end
  -- Another thread may have loaded it while waiting.
  if Stashes.data[id] then return Stashes.data[id] end
  local numbered
  items, numbered = Identity.load(items, "stash:" .. id)
  d = { items = items }
  Stashes.data[id] = d
  if numbered and not (def and def.temporary) then Store.touch("stash", id, id) end
  return d
end
-- The content is in memory once this returned: the functions below no longer wait.
Stashes.load = load

local function raw(items)
  local list = {}
  for i, st in ipairs(items) do list[i] = { name = st.name, count = st.count, metadata = st.metadata, id = st.id, o = st.o } end
  return list
end
Stashes.raw = raw

Store.define("stash", function(id)
  local d = Stashes.data[id]
  if not d then return nil end
  return "stash_save", { id, DB.encode(lsmp.json.array(raw(d.items))), lsmp.nowMs() }
end)

local function weightOf(items)
  local w = 0
  for _, st in ipairs(items) do
    local def = itemDef(st.name)
    w = w + (def and def.weight or 0) * st.count
  end
  return w
end

local function payload(id, d, def)
  local items = {}
  for i, st in ipairs(d.items) do items[i] = Inventory.info(st, i) end
  return { id = id, label = def.label, items = items, weight = weightOf(d.items), maxWeight = def.maxWeight }
end

-- Tells the players who have this stash open, and saves it.
local function changed(id)
  local d, def = Stashes.data[id], Stashes.def(id)
  if not d or not def then return end
  if not def.temporary then Store.touch("stash", id, id)
  elseif def.keep or def.netId then Drops.remember() end
  local p = payload(id, d, def)
  for src in pairs(Stashes.viewers[id] or {}) do
    lsmp.emitClient(src, "rlx:stash:update", p)
  end
  lsmp.emit("rlx:stashChanged", id)
end

Stashes.changed = changed

-- { id, label, items, weight, maxWeight } or nil.
function Stashes.get(id)
  local def = Stashes.def(id)
  if not def then return nil, "unknown stash" end
  local d, err = load(id)
  if not d then return nil, err end
  return payload(id, d, def)
end

function Stashes.add(id, name, count, metadata)
  local def = Stashes.def(id)
  if not def then return false, "unknown stash" end
  local idef = itemDef(name)
  if not idef then return false, E("cmd_bad_item", tostring(name)) end
  count = Util.toInt(count) or 1
  if count < 1 then return false, E("invalid_amount") end
  if metadata ~= nil and type(metadata) ~= "table" then return false, "metadata: table expected" end
  if type(metadata) == "table" and next(metadata) == nil then metadata = nil end
  local d, err = load(id)
  if not d then return false, err end
  if weightOf(d.items) + (idef.weight or 0) * count > def.maxWeight then return false, E("stash_full") end
  Stashes.put(id, name, count, metadata)
  return true
end

-- Adds without asking (the checks are done, the content is loaded).
function Stashes.put(id, name, count, metadata)
  local d, idef, holder = Stashes.data[id], itemDef(name), "stash:" .. id
  if not d then return false end
  local function add(n) d.items[#d.items + 1] = Identity.born({ name = name, count = n, metadata = metadata and Util.deepCopy(metadata) or nil }, holder) end
  if idef and idef.unique then
    for _ = 1, count do add(1) end
  else
    local target
    for _, st in ipairs(d.items) do
      if st.name == name and Util.equals(st.metadata, metadata) then target = st; break end
    end
    if target then target.count = target.count + count; Identity.merged(name, metadata, count) else add(count) end
  end
  changed(id)
  return true
end

-- which: stack number, item number (uid), or metadata to find, or nil (any).
function Stashes.remove(id, name, count, which)
  local def = Stashes.def(id)
  if not def then return false, "unknown stash" end
  count = Util.toInt(count) or 1
  if count < 1 then return false, E("invalid_amount") end
  local d, err = load(id)
  if not d then return false, err end
  local uid = type(which) == "string" and which or nil
  local slot = not uid and Util.toInt(which) or nil
  local md = type(which) == "table" and which or nil
  local function matches(i, st)
    if st.name ~= name then return false end
    if uid then return st.id == uid end
    if slot then return i == slot end
    if md then return Util.equals(st.metadata, md) end
    return true
  end
  local have = 0
  for i, st in ipairs(d.items) do if matches(i, st) then have = have + st.count end end
  if have < count then return false, E("not_enough_items") end
  local left = count
  for i, st in ipairs(d.items) do
    if left == 0 then break end
    if matches(i, st) then
      local take = math.min(st.count, left)
      st.count = st.count - take
      left = left - take
      Identity.taken(st, take, st.count == 0, "stash:" .. id)
    end
  end
  local kept = {}
  for _, st in ipairs(d.items) do if st.count > 0 then kept[#kept + 1] = st end end
  d.items = kept
  changed(id)
  return true
end

function Stashes.clear(id)
  local d, err = load(id)
  if not d then return false, err end
  for _, st in ipairs(d.items) do Identity.gone(st, "stash:" .. id) end
  d.items = {}
  changed(id)
  return true
end

---------------------------------------------------------------------------
-- Access
---------------------------------------------------------------------------

local function coordsOf(src)
  local ped = lsmp.getPlayerPed(src)
  return ped and lsmp.getEntityCoords(ped), ped
end

local function hasAccess(map, name, grade)
  if not map then return true end
  local min = map[name]
  return min ~= nil and grade >= min
end

-- The entity of the vehicle with this plate near a position: first the one
-- RLX spawned, otherwise the one carrying the plate (meta "rlx:plate") nearby.
local function vehicleByPlate(plate, near)
  local netId = Vehicles.spawned[plate]
  if netId and lsmp.entityExists(netId) and lsmp.getEntityMeta(netId, "rlx:plate") == plate then return netId end
  if not near then return nil end
  for _, id in ipairs(Util.entitiesInRadius(near, 12.0, { types = { "vehicle" } })) do
    if lsmp.getEntityMeta(id, "rlx:plate") == plate then
      Vehicles.spawned[plate] = id
      return id
    end
  end
  return nil
end
Stashes.vehicleByPlate = vehicleByPlate

-- true, or false and the reason.
function Stashes.canAccess(src, id)
  if not enabled() then return false, "stashes module disabled" end
  local P = Players[src]
  if not P then return false, E("cmd_not_loaded") end
  if P:isDead() then return false, E("stash_denied") end
  local def = Stashes.def(id)
  if not def then return false, E("stash_unknown") end
  local here, ped = coordsOf(src)
  if def.auto == "trunk" or def.auto == "glovebox" then
    if def.auto == "glovebox" then
      -- Does the vehicle they sit in carry this plate?
      local inVeh = ped and lsmp.getVehiclePedIsIn(ped)
      if not inVeh or lsmp.getEntityMeta(inVeh, "rlx:plate") ~= def.plate then
        lsmp.log(("[RLX] glovebox %s refused to #%d: vehicle %s, plate %s"):format(def.plate, src, tostring(inVeh), tostring(inVeh and lsmp.getEntityMeta(inVeh, "rlx:plate"))))
        return false, E("stash_no_vehicle")
      end
    else
      local netId = vehicleByPlate(def.plate, here)
      if not netId then
        lsmp.log(("[RLX] trunk %s refused to #%d: no vehicle with this plate within 12 m (spawned: %s)"):format(def.plate, src, tostring(Vehicles.spawned[def.plate])))
        return false, E("stash_no_vehicle")
      end
      local vc = lsmp.getEntityCoords(netId)
      if not here or not vc or Util.distance(here, vc) > (cfg().trunks.distance or 6.0) then return false, E("stash_too_far") end
    end
  elseif def.auto == "vtrunk" or def.auto == "vglovebox" then
    local netId = def.netId
    if not lsmp.entityExists(netId) or lsmp.getEntityType(netId) ~= "vehicle" then return false, E("stash_no_vehicle") end
    if def.auto == "vglovebox" then
      if not ped or lsmp.getVehiclePedIsIn(ped) ~= netId then return false, E("stash_no_vehicle") end
    else
      local vc = lsmp.getEntityCoords(netId)
      if not here or not vc or Util.distance(here, vc) > (cfg().trunks.distance or 6.0) then return false, E("stash_too_far") end
    end
  end
  if def.auto == "property" then
    -- Inside this property, with a key (or the owner), or a job that may search it.
    if Properties.inside[src] ~= def.property then return false, E("stash_too_far") end
    if not Properties.hasAccess(src, def.property) and Properties.list[def.property].owner ~= P.citizenid then
      local min = ((Config.Properties or {}).raidJobs or {})[P.job]
      if min == nil or P.jobGrade < min or not P.onDuty then return false, E("stash_denied") end
    end
    return true
  end
  if def.owner and def.owner ~= P.citizenid then return false, E("stash_denied") end
  if def.job or def.gang then
    local okJob = def.job and hasAccess(def.job, P.job, P.jobGrade)
    local okGang = def.gang and hasAccess(def.gang, P.gang, P.gangGrade)
    if not okJob and not okGang then return false, E("stash_denied") end
  end
  if def.coords then
    if not here or Util.distance(here, def.coords) > def.radius + 1.5 then return false, E("stash_too_far") end
  end
  return true
end

---------------------------------------------------------------------------
-- Open, deposit, take (the player, through the inventory window)
---------------------------------------------------------------------------

function Stashes.close(src)
  local id = Stashes.viewing[src]
  if not id then return true end
  Stashes.viewing[src] = nil
  if Stashes.viewers[id] then
    Stashes.viewers[id][src] = nil
    if not next(Stashes.viewers[id]) then Stashes.viewers[id] = nil end
  end
  lsmp.emit("rlx:stashClosed", src, id)
  return true
end

function Stashes.open(src, id)
  local ok, why = Stashes.canAccess(src, id)
  if not ok then return false, why end
  local def = Stashes.def(id)
  local data, refused = Hooks.run("openStash", { source = src, stash = id, label = def.label }, { "source", "stash" })
  if not data then return false, refused or E("stash_denied") end
  local p, err = Stashes.get(id)
  if not p then return false, err end
  Stashes.close(src)
  Stashes.viewing[src] = id
  Stashes.viewers[id] = Stashes.viewers[id] or {}
  Stashes.viewers[id][src] = true
  lsmp.emitClient(src, "rlx:stash:open", p)
  lsmp.emit("rlx:stashOpened", src, id)
  return true
end

-- From the player to the open stash: slot = stack of the player's inventory.
function Stashes.deposit(src, slot, count)
  local id = Stashes.viewing[src]
  if not id then return false, E("stash_unknown") end
  local ok, why = Stashes.canAccess(src, id)
  if not ok then Stashes.close(src); return false, why end
  local P = Players[src]
  slot = Util.toInt(slot)
  local st = slot and P.inventory[slot]
  if not st then return false, "stack not found" end
  count = Util.toInt(count) or 1
  if count < 1 or count > st.count then return false, E("not_enough_items") end
  local data, refused = Hooks.run("stashDeposit", { source = src, stash = id, item = st.name, count = count }, { "source", "stash", "item" })
  if not data then return false, refused or E("stash_denied") end
  count = Util.toInt(data.count)
  if not count or count < 1 or count > st.count then return false, E("invalid_amount") end
  local name, md = st.name, st.metadata and Util.deepCopy(st.metadata) or nil
  local def, d = Stashes.def(id), load(id)
  local idef = itemDef(name)
  if not d then return false, "stash unavailable" end
  if weightOf(d.items) + (idef and idef.weight or 0) * count > def.maxWeight then return false, E("stash_full") end
  local done, err = Identity.carry(function()
    local removed, err = P:removeItem(name, count, slot)
    if not removed then return false, err end
    local added, err2 = Stashes.add(id, name, count, md)
    if added then return true end
    Inventory.giveBack(P, name, count, md)
    return false, err2
  end)
  if not done then return false, err end
  Logs.write("stashes", L("log_stash_deposit"), ("%s [%s] → %s : %d × %s"):format(P:getName(), P.citizenid, id, count, name), "info")
  lsmp.emit("rlx:stashDeposit", src, id, name, count)
  return true
end

-- From the open stash to the player: slot = stack of the stash; toPos (optional):
-- the box of the player's grid where a new stack goes (dropped there).
function Stashes.take(src, slot, count, toPos)
  local id = Stashes.viewing[src]
  if not id then return false, E("stash_unknown") end
  local ok, why = Stashes.canAccess(src, id)
  if not ok then Stashes.close(src); return false, why end
  local P = Players[src]
  local d = load(id)
  slot = Util.toInt(slot)
  local st = d and slot and d.items[slot]
  if not st then return false, "stack not found" end
  count = Util.toInt(count) or 1
  if count < 1 or count > st.count then return false, E("not_enough_items") end
  local data, refused = Hooks.run("stashTake", { source = src, stash = id, item = st.name, count = count }, { "source", "stash", "item" })
  if not data then return false, refused or E("stash_denied") end
  count = Util.toInt(data.count)
  if not count or count < 1 or count > st.count then return false, E("invalid_amount") end
  local name, md = st.name, st.metadata and Util.deepCopy(st.metadata) or nil
  if not P:canCarryItem(name, count, md) then return false, E("inventory_full") end
  local before = {}
  for _, s in ipairs(P.inventory) do before[s] = true end
  -- An empty bag on the ground does not go away before the item is really taken.
  local done, err = Stashes.hold(id, function()
    return Identity.carry(function()
      local removed, err = Stashes.remove(id, name, count, slot)
      if not removed then return false, err end
      local added, err2 = P:addItem(name, count, md)
      if added then return true end
      Stashes.put(id, name, count, md)
      return false, err2
    end)
  end)
  if not done then return false, err end
  -- A new stack goes to the box it was dropped on (stacked onto the same item, or swapped).
  toPos = Util.toInt(toPos)
  if toPos then
    for i, s in ipairs(P.inventory) do
      if not before[s] and s.name == name then P:moveItem(i, toPos); break end
    end
  end
  Logs.write("stashes", L("log_stash_take"), ("%s [%s] ← %s : %d × %s"):format(P:getName(), P.citizenid, id, count, name), "info")
  lsmp.emit("rlx:stashTake", src, id, name, count)
  return true
end

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------

-- Runs fn while an emptied temporary stash stays: "rlx:stashChanged" is said again after.
function Stashes.hold(id, fn)
  Stashes.holding = Stashes.holding or {}
  Stashes.holding[id] = (Stashes.holding[id] or 0) + 1
  local r = table.pack(pcall(fn))
  Stashes.holding[id] = Stashes.holding[id] > 1 and Stashes.holding[id] - 1 or nil
  if Drops and Drops.check then Drops.check(id) end
  if not r[1] then error(r[2], 0) end
  return table.unpack(r, 2, r.n)
end

-- Temporary stashes of vehicles that disappeared are emptied.
function Stashes.sweep()
  local gone = {}
  for id, d in pairs(Stashes.data) do
    if id:match("^v") and Stashes.def(id) and Stashes.def(id).netId and not tempAlive(id, d) then gone[#gone + 1] = id end
  end
  for _, id in ipairs(gone) do
    for src in pairs(Stashes.viewers[id] or {}) do Stashes.close(src) end
    for _, st in ipairs(Stashes.data[id].items) do Identity.gone(st, "stash:" .. id) end
    Stashes.data[id] = nil
  end
  if #gone > 0 then Drops.remember() end
end

function Stashes.init()
  if not enabled() then return end
  setInterval(Stashes.sweep, 30000)
end

lsmp.on("playerLeave", function(src) Stashes.close(src) end)
lsmp.on("rlx:playerLogout", function(src) Stashes.close(src) end)
lsmp.on("rlx:playerDied", function(src) Stashes.close(src) end)
