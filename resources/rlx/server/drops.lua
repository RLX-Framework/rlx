-- RLX (server): items dropped on the ground (the inventory's "Drop").
-- A drop is a temporary stash at the player's feet ("drop:<n>"), with a bag
-- on the ground: anyone next to it opens it with the inventory key and takes
-- what is inside (Config.Drops.pickupPoint: also a "[E] Pick up" point). Close drops merge; a drop goes
-- away when it is empty, or after Config.Drops.minutes.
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
  Stashes.data[id], Stashes.defs[id], Stashes.dirty[id] = nil, nil, nil
  Props.remove(d.prop, "rlx")
  if d.point then Points.remove(d.point) end
end
Drops.remove = remove

local function isEmpty(id)
  local d = Stashes.data[id]
  return not d or #d.items == 0
end

-- The drop within 1.5 m (same instance), or a new one.
local function dropAt(c, dim)
  for id, d in pairs(Drops.list) do
    if d.dimension == dim and Util.distance(d.coords, c) <= 1.5 then return id end
  end
  Drops.auto = Drops.auto + 1
  local id = "drop:" .. Drops.auto
  local ground = { x = c.x, y = c.y, z = c.z - 0.98 }
  local ok, err = Stashes.register(id, { label = L("drop_label"), coords = c, radius = 2.0, temporary = true, maxWeight = 10000000 }, "rlx")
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
  local ok, e2 = P:removeItem(name, count, slot)
  if not ok then return false, e2 end
  local added, e3 = Stashes.add(id, name, count, md)
  if not added then P:addItem(name, count, md); return false, e3 end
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
lsmp.on("rlx:stashChanged", function(id)
  if Drops.list[id] and isEmpty(id) then remove(id) end
end)
setInterval(function()
  local minutes = Util.toNumber(cfg().minutes) or 15
  if minutes <= 0 or not next(Drops.list) then return end
  local now = lsmp.nowMs()
  for id, d in pairs(Drops.list) do
    if now - d.at > minutes * 60000 then remove(id) end
  end
end, 30000)
