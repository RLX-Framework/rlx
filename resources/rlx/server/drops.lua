-- RLX (server): items dropped on the ground (the inventory's "Drop").
-- A drop is a temporary stash at the player's feet ("drop:<n>"), with a bag
-- on the ground: anyone next to it opens it with the inventory key and takes
-- what is inside (Config.Drops.pickupPoint: also a "[E] Pick up" point). Close drops merge; a drop goes
-- away when it is empty, or after Config.Drops.minutes. Bags are saved like the rest
-- (server/store.lua): still there after a restart, or a crash.
--
--   RLX.DropItem(source, slot, count)       (the player's stack, like the window)
--   RLX.GetDrops()                          -> { { id, coords, dimension, items } }
--   RLX.GetNearbyDrop(source[, radius])     -> the id of the closest bag (2 m), or nil
--   (client: RLX.GetNearbyDrop() - the inventory window opens it on the right)
-- Hook "dropItem" { source, item, count, slot }. Event rlx:itemDropped (source, item, count, dropId).

Drops = { list = {}, auto = 0 }

local function cfg() return Config.Drops or {} end
local function enabled() return Modules.on("drops") and Modules.on("stashes") end

local function remove(id)
  local d = Drops.list[id]
  if not d then return end
  Drops.list[id] = nil
  for src in pairs(Stashes.viewers[id] or {}) do Stashes.close(src); lsmp.emitClient(src, "rlx:stash:close") end
  for _, st in ipairs(Stashes.data[id] and Stashes.data[id].items or {}) do Identity.gone(st, "stash:" .. id) end
  Stashes.data[id], Stashes.defs[id] = nil, nil
  Props.remove(d.prop, "rlx")
  if d.point then Points.remove(d.point) end
  Drops.remember()
end
Drops.remove = remove

local function isEmpty(id)
  local d = Stashes.data[id]
  return not d or #d.items == 0
end

local create

-- The drop within 1.5 m (same instance), or a new one.
local function dropAt(c, dim)
  for id, d in pairs(Drops.list) do
    if d.dimension == dim and Util.distance(d.coords, c) <= 1.5 then return id end
  end
  return create(c, dim)
end

create = function(c, dim)
  Drops.auto = Drops.auto + 1
  local id = "drop:" .. Drops.auto
  local ground = { x = c.x, y = c.y, z = c.z - 0.98 }
  local ok, err = Stashes.register(id, { label = L("drop_label"), coords = c, radius = 2.0, temporary = true, keep = true, maxWeight = 10000000 }, "rlx")
  if not ok then return nil, err end
  local d = { id = id, coords = c, dimension = dim, at = lsmp.nowMs(), prop = "drop_" .. Drops.auto }
  Drops.list[id] = d
  Props.add({ id = d.prop, model = cfg().model or "prop_paper_bag_small", coords = ground, dimension = dim, frozen = true }, "rlx")
  -- Opened with the inventory key next to it; the "[E] Pick up" point only if asked.
  if cfg().pickupPoint then
    d.point = "drop_" .. Drops.auto
    Points.add({ id = d.point, coords = c, radius = 1.6, text = L("drop_pick"), dimension = dim }, "rlx")
    lsmp.on("rlx:point:rlx:" .. d.point, function(src, action)
      if action == "press" and Drops.list[id] then lsmp.createThread(function() Stashes.open(src, id) end) end
    end)
  end
  return id
end

function Drops.drop(src, slot, count)
  if not enabled() then return false, E("refused") end
  local P = Players[src]
  if not P or P:isDead() then return false, E("refused") end
  slot = Util.toInt(slot)
  local st = slot and P.inventory[slot]
  if not st then return false, "stack not found" end
  count = Util.toInt(count) or st.count
  if count < 1 or count > st.count then return false, E("invalid_amount") end
  local data, why = Hooks.run("dropItem", { source = src, item = st.name, count = count, slot = slot }, { "item", "slot" })
  if not data then return false, why or E("refused") end
  count = Util.clamp(Util.toInt(data.count) or count, 1, st.count)
  local ped = lsmp.getPlayerPed(src)
  local c = ped and Util.vec(lsmp.getEntityCoords(ped))
  if not c then return false, E("refused") end
  local id, err = dropAt(c, lsmp.getPlayerDimension(src) or 0)
  if not id then return false, err end
  local name, md = st.name, st.metadata and Util.deepCopy(st.metadata) or nil
  local ok, e2 = Identity.carry(function()
    local removed, e2 = P:removeItem(name, count, slot)
    if not removed then return false, e2 end
    local added, e3 = Stashes.add(id, name, count, md)
    if added then return true end
    Inventory.giveBack(P, name, count, md)
    return false, e3
  end)
  if not ok then Drops.check(id); return false, e2 end
  Drops.list[id].at = lsmp.nowMs()
  pcall(Logs.write, "items", "Drop", ("%s [%s] dropped %dx %s (%s)"):format(P:getName(), P.citizenid, count, name, id))
  lsmp.emit("rlx:itemDropped", src, name, count, id)
  return true
end

-- The bag closest to a player (same instance, within radius, 2 m by default).
function Drops.nearest(src, radius)
  local ped = lsmp.getPlayerPed(src)
  local c = ped and Util.vec(lsmp.getEntityCoords(ped))
  if not c then return nil end
  local dim = lsmp.getPlayerDimension(src) or 0
  local best, bestD = nil, Util.toNumber(radius) or 2.0
  for id, d in pairs(Drops.list) do
    local dist = d.dimension == dim and Util.distance(d.coords, c) or math.huge
    if dist <= bestD and not isEmpty(id) then best, bestD = id, dist end
  end
  return best
end

function Drops.all()
  local out = {}
  for id, d in pairs(Drops.list) do
    local s = Stashes.data[id]
    out[#out + 1] = { id = id, coords = Util.deepCopy(d.coords), dimension = d.dimension, items = s and #s.items or 0 }
  end
  return out
end

-- Emptied: gone. Too old: gone.
function Drops.check(id)
  if Drops.list[id] and isEmpty(id) and not (Stashes.holding and Stashes.holding[id]) then remove(id) end
end
lsmp.on("rlx:stashChanged", function(id) Drops.check(id) end)

---------------------------------------------------------------------------
-- Kept: the bags, and the trunks of the vehicles that belong to nobody (these
-- come back after a reload of rlx only: after a restart the vehicle is gone).
---------------------------------------------------------------------------

function Drops.remember() Store.touch("ground", "all", "all") end

Store.define("ground", function()
  local bags, trunks = {}, {}
  for id, d in pairs(Drops.list) do
    local s = Stashes.data[id]
    if s and #s.items > 0 then
      bags[#bags + 1] = { x = d.coords.x, y = d.coords.y, z = d.coords.z, dim = d.dimension, items = lsmp.json.array(Stashes.raw(s.items)) }
    end
  end
  for id, s in pairs(Stashes.data) do
    if s.model and #s.items > 0 and id:match("^v") then
      trunks[#trunks + 1] = { id = id, model = s.model, items = lsmp.json.array(Stashes.raw(s.items)) }
    end
  end
  return "state_set", { "ground", DB.encode({ bags = lsmp.json.array(bags), trunks = lsmp.json.array(trunks) }) }
end)

function Drops.init()
  if not Modules.on("stashes") then return end
  local rows = DB.run("state_get", { "ground" })
  local saved = rows and rows[1] and DB.decode(rows[1].v, nil)
  if type(saved) ~= "table" then return end
  for _, t in ipairs(type(saved.trunks) == "table" and saved.trunks or {}) do
    local netId = Util.toInt(tostring(t.id):match(":(%d+)$"))
    if netId and not Stashes.data[t.id] and lsmp.entityExists(netId) and lsmp.getEntityModel(netId) == t.model then
      Stashes.data[t.id] = { items = (Identity.load(t.items, "stash:" .. t.id)), model = t.model }
    end
  end
  if not enabled() then return end
  local n = 0
  for _, b in ipairs(type(saved.bags) == "table" and saved.bags or {}) do
    local c = Util.vec(b)
    local id = c and create(c, Util.toInt(b.dim) or 0)
    if id then
      Stashes.data[id] = { items = (Identity.load(b.items, "stash:" .. id)) }
      n = n + 1
      Drops.check(id)
    end
  end
  if n > 0 then lsmp.log(("[RLX] %d bag(s) put back on the ground"):format(n)) end
  Drops.remember()
end
setInterval(function()
  local minutes = Util.toNumber(cfg().minutes) or 15
  if minutes <= 0 or not next(Drops.list) then return end
  local now, old = lsmp.nowMs(), {}
  for id, d in pairs(Drops.list) do if now - d.at > minutes * 60000 then old[#old + 1] = id end end
  for _, id in ipairs(old) do remove(id) end
end, 30000)
