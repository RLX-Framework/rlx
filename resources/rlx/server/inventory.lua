-- RLX: character inventory (simple, stacks, with metadata).
--
-- A stack = { name, count, metadata, pos, id, o }. Two copies of the same item with
-- the same metadata stack; a "unique" item never stacks. id and o: its
-- number and its origin (server/identity.lua).
-- Usable items are served by the resource that registered them
-- (RLX.RegisterUsableItem), through the local event "rlx:useItem:<name>".
--
-- To plug in another inventory: Config.Modules.inventory = false, then
-- the other resource replaces these methods with RLX.OverridePlayerMethod
-- (addItem, removeItem, getItem, getInventory...): the whole framework (and
-- every resource) then goes through it. See README.md.

Inventory = {}

local MAX_COUNT = 1000000

local function itemDef(name) return Registry.items[name] end

-- Positions: each stack has a box of the grid (pos, 1..Config.Inventory.slots),
-- kept and saved; the stack number (slot) stays its place in the list, as the
-- whole API knows it. The boxes 1-5 are the hotbar (keys 1-5).
local function maxSlots() return math.max(5, Util.toInt(Config.Inventory.slots) or 40) end
Inventory.maxSlots = maxSlots
Inventory.HOTBAR = 5

function Inventory.freePos(P)
  local used = {}
  for _, st in ipairs(P.inventory) do if st.pos then used[st.pos] = true end end
  for i = 1, maxSlots() do if not used[i] then return i end end
  return nil
end

-- Positions missing, doubled or out of the grid: given again (old saves).
function Inventory.fixPositions(P)
  local used = {}
  for _, st in ipairs(P.inventory) do
    local p = Util.toInt(st.pos)
    if p and p >= 1 and p <= maxSlots() and not used[p] then used[p] = true; st.pos = p else st.pos = nil end
  end
  for _, st in ipairs(P.inventory) do
    if not st.pos then
      for i = 1, maxSlots() do if not used[i] then st.pos = i; used[i] = true; break end end
    end
  end
end

function Inventory.info(stack, slot)
  local def = itemDef(stack.name) or {}
  local wdef = def.weapon and WeaponList and WeaponList[stack.name] or nil
  -- A copy can name itself: metadata.label / metadata.description (a key: "Car key · 12ABC345").
  local md = type(stack.metadata) == "table" and stack.metadata or {}
  return {
    -- A gun: the item of its rounds (the window shows how many are left).
    ammoType = wdef and wdef.kind == "gun" and wdef.ammo or nil,
    slot = slot,
    pos = stack.pos,
    name = stack.name,
    label = type(md.label) == "string" and md.label or def.label or stack.name,
    count = stack.count,
    weight = def.weight or 0,
    unique = def.unique or false,
    usable = def.usable or false,
    close = def.close or false,
    description = type(md.description) == "string" and md.description or def.description,
    image = def.image,
    -- The window's line icon when there is no picture (rlx_inventory/web/icons.js).
    icon = def.icon,
    weapon = def.weapon or nil,
    weaponKind = wdef and wdef.kind or nil,
    metadata = stack.metadata and Util.deepCopy(stack.metadata) or nil,
    -- Its number, and where it comes from: { by = resource, at = date in ms, from = the stack it was split from }.
    uid = stack.id,
    origin = stack.id and type(stack.o) == "table" and { by = stack.o.by, at = stack.o.at, from = stack.o.of } or nil,
  }
end

local function cleanMetadata(md)
  if md == nil or md == lsmp.null then return nil end
  if type(md) ~= "table" then return nil, "metadata: table expected" end
  if next(md) == nil then return nil end
  for k in pairs(md) do
    if type(k) ~= "string" then return nil, "metadata: text keys expected" end
  end
  local ok = pcall(lsmp.json.encode, md)
  if not ok then return nil, "metadata cannot be saved" end
  return Util.deepCopy(md)
end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------

function Player:rawInventory()
  local out = {}
  for i, st in ipairs(self.inventory) do
    out[i] = { name = st.name, count = st.count, metadata = st.metadata, pos = st.pos, id = st.id, o = st.o }
  end
  return out
end

function Player:getInventory()
  local out = {}
  local eq = self.weaponEquipped
  for i, st in ipairs(self.inventory) do
    out[i] = Inventory.info(st, i)
    if eq and type(st.metadata) == "table" and st.metadata.serial == eq.serial then out[i].equipped = true end
  end
  return out
end

function Player:getItemCount(name)
  local n = 0
  for _, st in ipairs(self.inventory) do
    if st.name == name then n = n + st.count end
  end
  return n
end

-- { name, label, count (total), weight, usable... }, or nil for an unknown item.
function Player:getItem(name)
  local def = itemDef(name)
  if not def then return nil end
  local info = Inventory.info({ name = name, count = self:getItemCount(name) }, nil)
  return info
end
Player.getInventoryItem = Player.getItem

function Player:getItemBySlot(slot)
  slot = Util.toInt(slot)
  local st = slot and self.inventory[slot]
  if not st then return nil end
  return Inventory.info(st, slot)
end

-- hasItem("bread"), hasItem("bread", 3), hasItem({ "bread", "water" })
function Player:hasItem(name, count)
  count = Util.toInt(count) or 1
  if type(name) == "table" then
    for _, n in ipairs(name) do
      if self:getItemCount(n) < count then return false end
    end
    return true
  end
  return self:getItemCount(name) >= count
end

function Player:getWeight()
  local w = 0
  for _, st in ipairs(self.inventory) do
    local def = itemDef(st.name)
    w = w + (def and def.weight or 0) * st.count
  end
  return w
end

function Player:getMaxWeight() return self.maxWeight end

function Player:setMaxWeight(w)
  w = Util.toInt(w)
  if not w or w < 0 then return false, "invalid weight" end
  self.maxWeight = w
  self:sync("maxWeight", w)
  return true
end

-- The weight, and a free box of the grid when it does not go on a stack already there.
function Player:canCarryItem(name, count, metadata)
  local def = itemDef(name)
  count = Util.toInt(count) or 1
  if not def or count < 1 then return false end
  if self:getWeight() + def.weight * count > self.maxWeight then return false end
  if type(metadata) ~= "table" or next(metadata) == nil then metadata = nil end
  local used, free = {}, 0
  for _, st in ipairs(self.inventory) do
    if not def.unique and st.name == name and Util.equals(st.metadata, metadata) then return true end
    if st.pos then used[st.pos] = true end
  end
  for i = 1, maxSlots() do if not used[i] then free = free + 1 end end
  return free >= (def.unique and count or 1)
end

---------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------

function Player:inventoryChanged()
  self:markDirty(true)
  self:sync("inventory", { items = self:getInventory(), weight = self:getWeight(), maxWeight = self.maxWeight })
  -- Money carried as items (cash): its balance follows the inventory, whatever
  -- moved it (given, dropped, stored, paid).
  self.carried = self.carried or {}
  for _, name in ipairs(Registry.accountOrder) do
    local item = Player.moneyItem(name)
    if item then
      local now = self:getItemCount(item)
      local before = self.carried[name]
      self.carried[name] = now
      if before ~= nil and before ~= now then
        self:sync("account", { name = name, label = Registry.accounts[name].label, money = now, item = item })
        lsmp.emit("rlx:moneyChanged", self.source, name, now, now - before, self.moneyReason or "inventory")
      end
    end
  end
end


-- Adds without asking anybody (the checks are done).
function Inventory.put(P, name, count, md)
  local def = itemDef(name)
  if def and def.unique then
    for _ = 1, count do
      P.inventory[#P.inventory + 1] = Identity.born({ name = name, count = 1, metadata = md and Util.deepCopy(md) or nil, pos = Inventory.freePos(P) }, P.citizenid)
    end
    return
  end
  for _, st in ipairs(P.inventory) do
    if st.name == name and Util.equals(st.metadata, md) then
      st.count = st.count + count
      Identity.merged(name, md, count)
      return
    end
  end
  P.inventory[#P.inventory + 1] = Identity.born({ name = name, count = count, metadata = md, pos = Inventory.freePos(P) }, P.citizenid)
end

-- The stacks of a save, cleaned (player.lua, offline.lua).
function Inventory.read(list)
  local out = {}
  for _, st in ipairs(type(list) == "table" and list or {}) do
    if type(st) == "table" and Util.isName(st.name) and (Util.toInt(st.count) or 0) > 0 then
      local md = st.metadata
      if type(md) ~= "table" or next(md) == nil then md = nil end
      out[#out + 1] = { name = st.name, count = Util.toInt(st.count), metadata = md, pos = Util.toInt(st.pos), id = st.id, o = st.o }
    end
  end
  return out
end

-- P: an xPlayer, or a character out of the game (offline.lua). ask(data): the hook.
-- true, the count and the metadata really added; or false and the reason.
function Inventory.add(P, name, count, metadata, ask)
  local def = itemDef(name)
  if not def then return false, E("cmd_bad_item", tostring(name)) end
  count = Util.toInt(count) or 1
  if count < 1 or count > MAX_COUNT then return false, E("invalid_amount") end
  local md, err = cleanMetadata(metadata)
  if err then return false, err end

  local data, why = ask({ item = name, count = count, metadata = md })
  if not data then return false, why or E("refused") end
  count = Util.toInt(data.count)
  if not count or count < 1 then return false, E("invalid_amount") end
  md, err = cleanMetadata(data.metadata)
  if err then return false, err end

  if not P:canCarryItem(name, count, md) then return false, E("inventory_full") end
  Inventory.put(P, name, count, md)
  P:inventoryChanged()
  return true, count, md
end

function Player:addItem(name, count, metadata)
  local ok, n, md = Inventory.add(self, name, count, metadata, function(data)
    data.source = self.source
    return Hooks.run("addItem", data, { "item" })
  end)
  if not ok then return false, n end
  lsmp.emit("rlx:itemAdded", self.source, name, n, md)
  return true
end

-- removeItem("bread", 2) ; removeItem("id_card", 1, { serial = "AB12" }) ;
-- removeItem("phone", 1, 4) for stack #4 ; removeItem("phone", 1, item.uid) for that very one.
function Player:removeItem(name, count, which)
  local ok, n, md = Inventory.remove(self, name, count, which, function(data)
    data.source = self.source
    return Hooks.run("removeItem", data, { "item", "slot", "metadata" })
  end)
  if not ok then return false, n end
  lsmp.emit("rlx:itemRemoved", self.source, name, n, md)
  return true
end

-- P and ask: as in Inventory.add. true, the count and the metadata of what left.
function Inventory.remove(P, name, count, which, ask)
  if not itemDef(name) and P:getItemCount(name) == 0 then return false, E("cmd_bad_item", tostring(name)) end
  count = Util.toInt(count) or 1
  if count < 1 or count > MAX_COUNT then return false, E("invalid_amount") end
  local slot = Util.toInt(which)
  if type(which) == "string" then
    slot = 0
    for i, st in ipairs(P.inventory) do if st.id == which then slot = i; break end end
  end
  local md = (type(which) == "table") and which or nil

  local function matches(i, st)
    if st.name ~= name then return false end
    if slot then return i == slot end
    if md then return Util.equals(st.metadata, md) end
    return true
  end

  local have = 0
  for i, st in ipairs(P.inventory) do
    if matches(i, st) then have = have + st.count end
  end
  if have < count then return false, E("not_enough_items") end

  local data, why = ask({ item = name, count = count, metadata = md, slot = slot })
  if not data then return false, why or E("refused") end
  count = Util.toInt(data.count)
  if not count or count < 1 or count > have then return false, E("invalid_amount") end

  -- Stacks without metadata go first.
  local order = {}
  for i, st in ipairs(P.inventory) do
    if matches(i, st) then order[#order + 1] = i end
  end
  table.sort(order, function(a, b)
    local ma, mb = P.inventory[a].metadata ~= nil, P.inventory[b].metadata ~= nil
    if ma ~= mb then return not ma end
    return a < b
  end)
  local left = count
  local removedMeta
  for _, i in ipairs(order) do
    local st = P.inventory[i]
    local take = math.min(st.count, left)
    st.count = st.count - take
    left = left - take
    Identity.taken(st, take, st.count == 0, P.citizenid)
    removedMeta = removedMeta or st.metadata
    if left == 0 then break end
  end
  local kept = {}
  for _, st in ipairs(P.inventory) do
    if st.count > 0 then kept[#kept + 1] = st end
  end
  P.inventory = kept
  P:inventoryChanged()
  return true, count, removedMeta
end

function Player:setItemMetadata(slot, metadata)
  slot = Util.toInt(slot)
  local st = slot and self.inventory[slot]
  if not st then return false, "stack not found" end
  local md, err = cleanMetadata(metadata)
  if err then return false, err end
  st.metadata = md
  self:inventoryChanged()
  return true
end

-- Move a stack to a box of the grid: swapped with what is there; the same
-- item (same metadata, stackable) is merged instead.
function Player:moveItem(slot, toPos)
  slot, toPos = Util.toInt(slot), Util.toInt(toPos)
  local st = slot and self.inventory[slot]
  if not st or not toPos or toPos < 1 or toPos > Inventory.maxSlots() then return false, "invalid move" end
  if st.pos == toPos then return true end
  local other, otherI
  for i, x in ipairs(self.inventory) do if x.pos == toPos and i ~= slot then other, otherI = x, i end end
  local def = itemDef(st.name)
  local moved = { { st, st.pos }, { other, other and other.pos } }
  if other and other.name == st.name and def and not def.unique and Util.equals(other.metadata, st.metadata) then
    other.count = other.count + st.count
    Identity.gone(st, self.citizenid, true)
    table.remove(self.inventory, slot)
  else
    if other then other.pos = st.pos end
    st.pos = toPos
  end
  -- The weapon in hand taken out of the hotbar (boxes 1-5): put away.
  local eq = self.weaponEquipped
  if eq and WeaponItems and WeaponItems.unequip then
    for _, m in ipairs(moved) do
      local s, was = m[1], m[2]
      if s and was and was <= Inventory.HOTBAR and (s.pos or 0) > Inventory.HOTBAR
        and ((s.metadata and s.metadata.serial) or s.name) == eq.serial then
        WeaponItems.unequip(self, true)
      end
    end
  end
  self:inventoryChanged()
  return true
end

-- Split a stack: count of it goes to a free box (or toPos if free).
function Player:splitItem(slot, count, toPos)
  slot, count, toPos = Util.toInt(slot), Util.toInt(count), Util.toInt(toPos)
  local st = slot and self.inventory[slot]
  if not st or not count or count < 1 or count >= st.count then return false, E("invalid_amount") end
  local def = itemDef(st.name)
  if def and def.unique then return false, E("invalid_amount") end
  local pos = toPos
  if pos then for _, x in ipairs(self.inventory) do if x.pos == pos then pos = nil; break end end end
  pos = pos or Inventory.freePos(self)
  if not pos then return false, E("inventory_full") end
  st.count = st.count - count
  self.inventory[#self.inventory + 1] = Identity.split(st, { name = st.name, count = count, metadata = st.metadata and Util.deepCopy(st.metadata) or nil, pos = pos }, self.citizenid)
  self:inventoryChanged()
  return true
end

-- The stack number at a box of the grid (hotbar keys 1-5).
function Player:slotAtPos(pos)
  pos = Util.toInt(pos)
  for i, st in ipairs(self.inventory) do if st.pos == pos then return i end end
  return nil
end

function Player:clearInventory()
  for _, st in ipairs(self.inventory) do Identity.gone(st, self.citizenid) end
  self.inventory = {}
  self:inventoryChanged()
  lsmp.emit("rlx:inventoryCleared", self.source)
  return true
end

---------------------------------------------------------------------------
-- Use, give
---------------------------------------------------------------------------

-- name -> { [resource] = true }; "rlx" for a local handler.
Inventory.usable = {}
Inventory.localUse = {}

function Inventory.registerUsable(name, resource, fn)
  if not Util.isName(name) then return false, "invalid name" end
  local set = Inventory.usable[name] or {}
  set[resource] = true
  Inventory.usable[name] = set
  if fn then Inventory.localUse[name] = fn end
  return true
end

function Inventory.use(src, slot)
  local P = Players[src]
  if not P then return false end
  local st = P.inventory[Util.toInt(slot) or -1]
  if not st then return false, "stack not found" end
  local def = itemDef(st.name)
  local handlers = Inventory.usable[st.name]
  if not def or not def.usable or not handlers or not next(handlers) then
    return false, E("item_not_usable")
  end
  local info = Inventory.info(st, Util.toInt(slot))
  local data, why = Hooks.run("useItem", { source = src, item = st.name, slot = info.slot, metadata = info.metadata }, { "item", "slot", "metadata" })
  if not data then return false, why end
  local fn = Inventory.localUse[st.name]
  if fn then
    local ok, err = pcall(fn, src, info)
    if not ok then lsmp.warn("[RLX] using " .. st.name .. ": " .. tostring(err)) end
  end
  lsmp.emit("rlx:useItem:" .. st.name, src, info)
  lsmp.emit("rlx:itemUsed", src, st.name, info)
  return true, def.close
end

-- Takes `count` of an item away without asking: the same copy (md) first, the last ones first.
function Inventory.takeFrom(list, name, count, md, holder)
  local left = count
  for pass = 1, 2 do
    for i = #list, 1, -1 do
      local st = list[i]
      if left > 0 and st.name == name and (pass == 2 or Util.equals(st.metadata, md)) then
        local n = math.min(left, st.count)
        st.count, left = st.count - n, left - n
        Identity.taken(st, n, st.count == 0, holder)
        if st.count == 0 then table.remove(list, i) end
      end
    end
  end
end

-- Gives back what was just taken away, when the other half of an exchange was refused.
-- Nothing can refuse it (weight, hooks): it was there a moment ago.
-- reason: money (name = the account) instead of an item.
function Inventory.giveBack(P, name, count, md, reason)
  if reason then
    local item = Player.moneyItem(name)
    if not item then
      P.accounts[name] = (P.accounts[name] or 0) + count
      P:markDirty(true)
      P:sync("account", P:getAccount(name))
      lsmp.emit("rlx:moneyChanged", P.source, name, P.accounts[name], count, reason)
      return true
    end
    name, md = item, nil
    P.moneyReason = reason
  end
  Inventory.put(P, name, count, md)
  Inventory.fixPositions(P)
  P:inventoryChanged()
  P.moneyReason = nil
  return true
end

-- Are both players close enough to each other?
function Inventory.near(a, b)
  if lsmp.getPlayerDimension(a) ~= lsmp.getPlayerDimension(b) then return false end
  local pa, pb = lsmp.getPlayerPed(a), lsmp.getPlayerPed(b)
  local ca, cb = pa and lsmp.getEntityCoords(pa), pb and lsmp.getEntityCoords(pb)
  if not ca or not cb then return false end
  -- A bit of margin: server positions lag a few tens of ms.
  return Util.distance(ca, cb) <= Config.Inventory.giveDistance + 1.5
end

function Inventory.give(src, target, slot, count)
  local P, T = Players[src], Players[target]
  if not P or not T or src == target then return false, E("nobody_near") end
  if not Inventory.near(src, target) then return false, E("nobody_near") end
  slot = Util.toInt(slot)
  local st = slot and P.inventory[slot]
  if not st then return false, "stack not found" end
  count = Util.toInt(count) or 1
  if count < 1 or count > st.count then return false, E("not_enough_items") end
  local data, why = Hooks.run("giveItem", { source = src, target = target, item = st.name, count = count, slot = slot }, { "target", "item", "slot" })
  if not data then return false, why end
  count = Util.toInt(data.count)
  if not count or count < 1 or count > st.count then return false, E("invalid_amount") end
  local name, md = st.name, st.metadata and Util.deepCopy(st.metadata) or nil
  if not T:canCarryItem(name, count, md) then return false, E("inventory_full") end
  local ok, err = Identity.carry(function()
    local removed, err = P:removeItem(name, count, slot)
    if not removed then return false, err end
    local added, err2 = T:addItem(name, count, md)
    if added then return true end
    -- The other player did not get it after all: back where it was.
    Inventory.giveBack(P, name, count, md)
    return false, err2
  end)
  if not ok then return false, err end
  local label = (itemDef(name) or {}).label or name
  P:showNotification(L("gave_item", count, label), "success")
  T:showNotification(L("got_item", count, label), "success")
  lsmp.emit("rlx:itemGiven", src, target, name, count)
  return true
end

function Inventory.giveMoney(src, target, amount)
  local P, T = Players[src], Players[target]
  if not P or not T or src == target then return false, E("nobody_near") end
  if not Inventory.near(src, target) then return false, E("nobody_near") end
  amount = Util.toInt(amount)
  if not amount or amount < 1 then return false, E("invalid_amount") end
  if P:getMoney() < amount then return false, E("not_enough_money") end
  local data, why = Hooks.run("giveMoney", { source = src, target = target, account = "money", amount = amount }, { "target", "account" })
  if not data then return false, why end
  amount = Util.toInt(data.amount)
  if not amount or amount < 1 then return false, E("invalid_amount") end
  local ok, err = Identity.carry(function()
    local removed, err = P:removeMoney(amount, "give:" .. T.citizenid)
    if not removed then return false, err end
    local added, err2 = T:addMoney(amount, "give:" .. P.citizenid)
    if added then return true end
    Inventory.giveBack(P, "money", amount, nil, "give-refund")
    return false, err2
  end)
  if not ok then return false, err end
  P:showNotification(L("gave_money", Util.formatMoney(amount)), "success")
  T:showNotification(L("got_money", Util.formatMoney(amount)), "success")
  return true
end
