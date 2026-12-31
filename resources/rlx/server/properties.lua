-- RLX: homes (properties module), table rlx_properties.
--
-- A property = a door in the world (entrance), an interior (Config.Properties.interiors
-- or RLX.AddPropertyInterior), a price, an owner (citizenid), key holders and a lock.
-- Going in puts the player in the property's own instance: two owners of the
-- same interior never meet. Its stash is "property:<id>" (owner and key
-- holders, inside). A player who leaves the game inside comes back inside.
--
--   local id = RLX.AddProperty({ id = "vinewood_12", label = "12 Vinewood Hills", entrance = { x, y, z, heading },
--     interior = "medium", price = 85000 })          -- kept in the database; called again: updated
--   RLX.BuyProperty(source, id)  RLX.SellProperty(source, id)  RLX.SetPropertyOwner(id, citizenid | nil)
--   RLX.GivePropertyKey(id, citizenid)  RLX.RemovePropertyKey(id, citizenid)  RLX.HasPropertyAccess(source, id)
--   RLX.EnterProperty(source, id, { force = true })  RLX.ExitProperty(source)  RLX.GetPlayerProperty(source)
--   RLX.SetPropertyLocked(id, true)  RLX.SetPropertyData(id, key, value)
-- Hooks enterProperty (source, property, force), buyProperty (source, property, price, account).
-- Events rlx:propertyEntered / rlx:propertyExited (source, id), rlx:propertyOwnerChanged (id, owner, old),
-- rlx:propertyKeysChanged (id, citizenid, has), rlx:propertyChanged (id).

Properties = { list = {}, inside = {}, instances = {}, interiors = {}, loaded = false }

local function enabled() return Modules.on("properties") end
local cfg = function() return Config.Properties or {} end

DB.SQL.prop_all = "SELECT id, label, owner, price, interior, entrance, data FROM rlx_properties"
DB.SQL.prop_upsert = "INSERT INTO rlx_properties (id, label, owner, price, interior, entrance, data, created) VALUES (?, ?, '', ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE label = VALUES(label), price = VALUES(price), interior = VALUES(interior), entrance = VALUES(entrance)"
DB.SQL.prop_save = "UPDATE rlx_properties SET owner = ?, data = ? WHERE id = ?"
DB.SQL.prop_delete = "DELETE FROM rlx_properties WHERE id = ?"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_properties (
    id VARCHAR(48) NOT NULL PRIMARY KEY,
    label VARCHAR(64) NOT NULL,
    owner VARCHAR(16) NOT NULL DEFAULT '',
    price BIGINT NOT NULL DEFAULT 0,
    interior VARCHAR(32) NOT NULL,
    entrance VARCHAR(255) NOT NULL,
    data MEDIUMTEXT NOT NULL,
    created BIGINT NOT NULL,
    KEY by_owner (owner)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

---------------------------------------------------------------------------
-- Interiors
---------------------------------------------------------------------------

local function cleanPoint(v)
  local c = Util.vec(v)
  if not c then return nil end
  c.heading = Util.toNumber(Util.field(v, "heading")) or 0.0
  return c
end

-- key -> { label, spawn, stash, wardrobe }.
function Properties.addInterior(key, def)
  if type(key) ~= "string" or not key:match("^[%w_%-]+$") or #key > 32 then return false, "invalid interior name" end
  if type(def) ~= "table" then return false, "interior: table expected" end
  local spawn = cleanPoint(def.spawn)
  if not spawn then return false, "interior spawn expected: " .. key .. ": { x, y, z, heading }" end
  Properties.interiors[key] = {
    key = key, label = tostring(Util.tr(def.label) or key):sub(1, 64), spawn = spawn,
    stash = def.stash and Util.vec(def.stash) or nil, wardrobe = def.wardrobe and Util.vec(def.wardrobe) or nil,
  }
  return true
end

for key, def in pairs(cfg().interiors or {}) do
  local ok, err = Properties.addInterior(key, def)
  if not ok then lsmp.warn("[RLX] Config.Properties.interiors: " .. tostring(err)) end
end

function Properties.interiorList()
  local out = {}
  for _, i in pairs(Properties.interiors) do out[#out + 1] = Util.deepCopy(i) end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

local function keyList(p)
  local out = {}
  for cid in pairs(p.keys) do out[#out + 1] = cid end
  table.sort(out)
  return out
end

-- Saved with everything that changed at the same time: the price paid, the key...
Store.define("property", function(p)
  if Properties.list[p.id] ~= p then return nil end
  return "prop_save", { p.owner or "", DB.encode({ keys = keyList(p), locked = p.locked, custom = p.data, v = p.lockV }), p.id }
end)

local function save(p) Store.touch("property", p.id, p) end

local function fromRow(r)
  local data = DB.decode(r.data, {}) or {}
  local keys = {}
  for _, cid in ipairs(type(data.keys) == "table" and data.keys or {}) do keys[tostring(cid)] = true end
  local owner = r.owner ~= lsmp.null and r.owner ~= "" and r.owner or nil
  return {
    id = r.id, label = r.label, owner = owner, price = Util.toInt(r.price) or 0, interior = r.interior,
    entrance = cleanPoint(DB.decode(r.entrance, nil)) or { x = 0.0, y = 0.0, z = 0.0, heading = 0.0 },
    keys = keys, locked = data.locked ~= false, data = type(data.custom) == "table" and data.custom or {},
    -- The version of the locks: a key made for another version opens nothing.
    lockV = Util.toInt(data.v) or 1,
  }
end

function Properties.load()
  local rows, err = DB.run("prop_all", {})
  if not rows then lsmp.warn("[RLX] properties: " .. tostring(err)); return end
  for _, r in ipairs(rows) do Properties.list[r.id] = fromRow(r) end
  Properties.loaded = true
end

local function waitLoaded()
  local waited = 0
  while not Properties.loaded and waited < 15000 do lsmp.wait(100); waited = waited + 100 end
  return Properties.loaded
end

local function insideCount(id)
  local n = 0
  for _, pid in pairs(Properties.inside) do if pid == id then n = n + 1 end end
  return n
end

local function public(p)
  local interior = Properties.interiors[p.interior]
  return {
    id = p.id, label = p.label, owner = p.owner, price = p.price, interior = p.interior,
    interiorLabel = interior and interior.label or p.interior, entrance = Util.deepCopy(p.entrance),
    keys = keyList(p), locked = p.locked, data = Util.deepCopy(p.data), forSale = p.owner == nil and p.price > 0,
    inside = insideCount(p.id),
  }
end

local function changed(p)
  lsmp.emit("rlx:propertyChanged", p.id)
  lsmp.emitAllClients("rlx:propertyChanged", p.id)
end

local function newId()
  for _ = 1, 50 do
    local id = ("p%06d"):format(math.random(0, 999999))
    if not Properties.list[id] then return id end
  end
  return nil
end

-- Creates or updates (same id: label, place, interior and price change; owner, keys and stash stay).
function Properties.add(def)
  if not enabled() then return nil, "properties module disabled" end
  if type(def) ~= "table" then return nil, "table expected" end
  local id = def.id ~= nil and tostring(def.id) or newId()
  if not id or not id:match("^[%w_%-]+$") or #id > 48 then return nil, "invalid property id" end
  local entrance = cleanPoint(def.entrance)
  if not entrance then return nil, "entrance { x, y, z, heading } expected" end
  local interior = tostring(def.interior or "")
  if not Properties.interiors[interior] then return nil, "unknown interior: " .. interior end
  local label = tostring(Util.tr(def.label) or id):sub(1, 64)
  local price = math.max(0, Util.toInt(def.price) or 0)
  if not DB.waitReady(15000) or not waitLoaded() then return nil, E("db_unavailable") end
  local res, err = DB.run("prop_upsert", { id, label, price, interior, DB.encode(entrance), DB.encode({ keys = {}, locked = true, custom = {} }), lsmp.nowMs() })
  if not res then return nil, err end
  local p = Properties.list[id]
  if p then
    p.label, p.entrance, p.interior, p.price = label, entrance, interior, price
  else
    p = { id = id, label = label, owner = nil, price = price, interior = interior, entrance = entrance, keys = {}, locked = true, data = {}, lockV = 1 }
    Properties.list[id] = p
  end
  changed(p)
  return id
end

function Properties.remove(id)
  local p = Properties.list[tostring(id)]
  if not p then return false end
  for src, pid in pairs(Properties.inside) do if pid == p.id then Properties.exit(src) end end
  local res, err = DB.run("prop_delete", { p.id })
  if not res then return false, err end
  Properties.list[p.id] = nil
  lsmp.emit("rlx:propertyRemoved", p.id)
  lsmp.emitAllClients("rlx:propertyChanged", p.id)
  return true
end

function Properties.get(id)
  local p = Properties.list[tostring(id)]
  return p and public(p) or nil
end

-- filter = { owner = citizenid, forSale = true, interior = "medium" }
function Properties.all(filter)
  filter = type(filter) == "table" and filter or {}
  local out = {}
  for _, p in pairs(Properties.list) do
    if (filter.owner == nil or p.owner == filter.owner) and (not filter.forSale or (p.owner == nil and p.price > 0))
      and (filter.interior == nil or p.interior == filter.interior) then
      out[#out + 1] = public(p)
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

-- The properties a character owns, or holds a key of: { { id, label, owner = true|false } }.
function Properties.ofCharacter(cid)
  local out = {}
  for _, p in pairs(Properties.list) do
    if p.owner == cid or p.keys[cid] then
      local x = public(p)
      x.owned = p.owner == cid
      out[#out + 1] = x
    end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

local function citizen(who)
  if type(who) == "string" then return who end
  local P = Players[Util.toInt(who) or -1]
  return P and P.citizenid or nil
end

-- Keys are items (Config.Properties.keyItems, on by default): a house_key copy
-- opens one property, as long as its locks were not changed since it was made.
local KEY = "house_key"
local function keyItems() return cfg().keyItems ~= false and Registry.items[KEY] ~= nil end

local function keySlots(P, p, valid)
  local out = {}
  for i, st in ipairs(P:rawInventory()) do
    local md = st.name == KEY and st.metadata
    if type(md) == "table" and md.property == p.id and (not valid or md.v == p.lockV) then out[#out + 1] = i end
  end
  return out
end

-- who: a player (source) or a citizenid. With key items, a player needs a
-- valid key on them; a citizenid alone (offline) counts only as the owner.
function Properties.hasAccess(who, id)
  local p = Properties.list[tostring(id)]
  if not p then return false end
  if keyItems() then
    local P = (math.type(who) == "integer" or type(who) == "number") and Players[Util.toInt(who)] or nil
    if P then return #keySlots(P, p, true) > 0 end
    return type(who) == "string" and who == p.owner
  end
  local cid = citizen(who)
  return cid ~= nil and (p.owner == cid or p.keys[cid] == true)
end

local function giveKeyItem(P, p)
  return P:addItem(KEY, 1, { property = p.id, v = p.lockV, label = L("housekey_label", p.label), description = L("housekey_description", p.label) })
end

local function onlineOf(who)
  if math.type(who) == "integer" or type(who) == "number" then return Players[Util.toInt(who)] end
  local src = type(who) == "string" and PlayerByCitizen[who]
  return src and Players[src] or nil
end

-- A function that puts the owner, the keys and the locks back as they are now.
function Properties.photo(id)
  local p = Properties.list[tostring(id)]
  if not p then return function() end end
  local owner, keys, locked, v = p.owner, p.keys, p.locked, p.lockV
  return function()
    local cid = p.owner
    -- The key of the locks that go away.
    local P = p.lockV ~= v and onlineOf(cid)
    if P then
      local slots = keySlots(P, p, true)
      for i = #slots, 1, -1 do P:removeItem(KEY, 1, slots[i]) end
    end
    p.owner, p.keys, p.locked, p.lockV = owner, keys, locked, v
    save(p)
    lsmp.emit("rlx:propertyOwnerChanged", p.id, owner, cid)
    changed(p)
  end
end

-- withKey: an owner in game who cannot receive the key (no room, refused by a
-- hook) does not become the owner.
function Properties.setOwner(id, cid, withKey)
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  if cid ~= nil and (type(cid) ~= "string" or cid == "") then return false, "citizenid expected" end
  local old, keys, locked, v = p.owner, p.keys, p.locked, p.lockV
  -- New owner: new locks, the old keys open nothing any more.
  p.owner, p.keys, p.locked, p.lockV = cid, {}, true, (p.lockV or 1) + 1
  local P = cid and keyItems() and onlineOf(cid)
  if P then
    local ok, why = giveKeyItem(P, p)
    if not ok and withKey then
      p.owner, p.keys, p.locked, p.lockV = old, keys, locked, v
      return false, why
    end
  end
  save(p)
  lsmp.emit("rlx:propertyOwnerChanged", p.id, cid, old)
  changed(p)
  return true
end

-- A key for someone: an item for a player in game (key items), or a name on the list.
function Properties.giveKey(id, who)
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  local hooked, why = Hooks.run("givePropertyKey", { property = p.id, target = who }, { "property", "target" })
  if not hooked then return false, why or E("refused") end
  if keyItems() then
    local P = onlineOf(who)
    if not P then return false, E("cmd_not_loaded") end
    local ok, why = giveKeyItem(P, p)
    if not ok then return false, why end
    lsmp.emit("rlx:propertyKeysChanged", p.id, P.citizenid, true)
    changed(p)
    return true
  end
  local cid = citizen(who)
  if not cid then return false, "citizenid expected" end
  if p.owner == cid or p.keys[cid] then return true end
  local n = 0
  for _ in pairs(p.keys) do n = n + 1 end
  if n >= (Util.toInt(cfg().maxKeys) or 10) then return false, E("property_too_many_keys") end
  p.keys[cid] = true
  save(p)
  lsmp.emit("rlx:propertyKeysChanged", p.id, cid, true)
  changed(p)
  return true
end

-- Takes the keys of this property back from someone (key items: from a player in game).
function Properties.removeKey(id, who)
  local p = Properties.list[tostring(id)]
  if not p then return false end
  local hooked, why = Hooks.run("removePropertyKey", { property = p.id, target = who }, { "property", "target" })
  if not hooked then return false, why or E("refused") end
  local had = false
  local P = onlineOf(who)
  if P then
    local slots = keySlots(P, p, false)
    for i = #slots, 1, -1 do if P:removeItem(KEY, 1, slots[i]) then had = true end end
  end
  local cid = citizen(who)
  if cid and p.keys[cid] then p.keys[cid] = nil; save(p); had = true end
  if had then
    lsmp.emit("rlx:propertyKeysChanged", p.id, P and P.citizenid or cid, false)
    changed(p)
  end
  return had
end

-- New locks: every key made before opens nothing; the owner (in game) gets a new one.
function Properties.changeLocks(id)
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  local hooked, why = Hooks.run("changePropertyLocks", { property = p.id }, { "property" })
  if not hooked then return false, why or E("refused") end
  local v, keys = p.lockV, p.keys
  p.lockV, p.keys = (v or 1) + 1, {}
  local P = p.owner and keyItems() and onlineOf(p.owner)
  if P then
    -- Without the new key (no room, refused by a hook), the locks stay.
    local ok, err = giveKeyItem(P, p)
    if not ok then
      p.lockV, p.keys = v, keys
      return false, err
    end
  end
  save(p)
  lsmp.emit("rlx:propertyLocksChanged", p.id)
  changed(p)
  return true
end

function Properties.setLocked(id, locked)
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  local hooked, why = Hooks.run("lockProperty", { property = p.id, locked = locked == true }, { "property", "locked" })
  if not hooked then return false, why or E("refused") end
  p.locked = locked == true
  save(p)
  changed(p)
  return true
end

-- Free data of a resource, kept with the property (a garage, upgrades, a doorbell name...).
function Properties.setData(id, key, value)
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  if type(key) ~= "string" or #key > 64 then return false, "key expected" end
  p.data[key] = value
  save(p)
  changed(p)
  return true
end

---------------------------------------------------------------------------
-- Buying and selling
---------------------------------------------------------------------------

local function ownedCount(cid)
  local n = 0
  for _, p in pairs(Properties.list) do if p.owner == cid then n = n + 1 end end
  return n
end

-- RLX.BuyProperty(source, id, account): pays the price, becomes the owner.
function Properties.buy(src, id, account)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  if p.owner ~= nil or p.price <= 0 then return false, E("property_not_for_sale") end
  local max = Util.toInt(cfg().maxOwned) or 0
  if max > 0 and ownedCount(P.citizenid) >= max then return false, E("property_max_owned", max) end
  account = type(account) == "string" and account or cfg().account or "bank"
  local data, why = Hooks.run("buyProperty", { source = P.source, property = p.id, price = p.price, account = account }, { "property", "account" })
  if not data then return false, why or E("refused") end
  local price = math.max(0, Util.toInt(data.price) or p.price)
  local steps = { { "setPropertyOwner", p.id, P.citizenid } }
  local soc = cfg().society
  if price > 0 then
    table.insert(steps, 1, { "removeAccountMoney", P.source, account, price, "property:" .. p.id })
    if soc and Societies.list[soc] then steps[#steps + 1] = { "addSocietyMoney", soc, price, "property:" .. p.id } end
  end
  local ok, err = Transact.run(steps)
  if not ok then return false, err end
  lsmp.emit("rlx:propertyBought", P.source, p.id, price)
  return true, price
end

-- RLX.SellProperty(source, id): the owner sells it back (Config.Properties.sellPercent of its price).
function Properties.sell(src, id)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  if p.owner ~= P.citizenid then return false, E("property_not_owner") end
  local amount = math.floor(p.price * (Util.toNumber(cfg().sellPercent) or 60) / 100)
  local hooked, why = Hooks.run("sellProperty", { source = P.source, property = p.id, price = amount }, { "property" })
  if not hooked then return false, why or E("refused") end
  amount = math.max(0, Util.toInt(hooked.price) or amount)
  local soc = cfg().society
  local steps = { { "setPropertyOwner", p.id, nil } }
  if amount > 0 then
    if soc and Societies.list[soc] then
      if Societies.getMoney(soc) < amount then return false, E("shop_no_cash") end
      steps[#steps + 1] = { "removeSocietyMoney", soc, amount, "property-sell:" .. p.id }
    end
    steps[#steps + 1] = { "addAccountMoney", P.source, cfg().account or "bank", amount, "property-sell:" .. p.id }
  end
  local ok, err = Transact.run(steps)
  if not ok then return false, err end
  lsmp.emit("rlx:propertySold", P.source, p.id, amount)
  return true, amount
end

---------------------------------------------------------------------------
-- Going in and out
---------------------------------------------------------------------------

local function instanceOf(p)
  local d = Properties.instances[p.id]
  if d and Instances.list[d] then return d end
  local id, err = Instances.create({ name = "property:" .. p.id, population = false }, "rlx")
  if not id then return nil, err end
  Properties.instances[p.id] = id
  return id
end

local function releaseInstance(id)
  local d = Properties.instances[id]
  if d and insideCount(id) == 0 then
    Properties.instances[id] = nil
    Instances.delete(d)
  end
end

local function moveTo(src, c)
  API.fns.setPlayerCoords(nil, src, c, { heading = c.heading })
end

-- -> true, or false and the reason. opts.force: even locked and without a key
-- (a visitor let in, a police search). opts.resume: back in after a reconnection.
function Properties.enter(src, id, opts)
  src = Util.toInt(src)
  local P = Players[src or -1]
  if not P then return false, E("cmd_not_loaded") end
  local p = Properties.list[tostring(id)]
  if not p then return false, E("property_unknown") end
  local interior = Properties.interiors[p.interior]
  if not interior then return false, "unknown interior: " .. tostring(p.interior) end
  opts = type(opts) == "table" and opts or {}
  if Properties.inside[src] == p.id then return true end
  if not opts.resume and P:isDead() then return false, E("refused") end
  local force = opts.force == true
  if not force and p.locked and not Properties.hasAccess(src, p.id) then return false, E("property_locked") end
  local data, why = Hooks.run("enterProperty", { source = src, property = p.id, force = force }, { "property", "force" })
  if not data then return false, why or E("refused") end
  if Properties.inside[src] then Properties.exit(src, true) end
  local dim, err = instanceOf(p)
  if not dim then return false, err end
  Properties.inside[src] = p.id
  P:setMeta("property", p.id)
  Instances.setPlayer(src, dim, false)
  moveTo(src, interior.spawn)
  lsmp.emitClient(src, "rlx:propertyEntered", {
    id = p.id, label = p.label, interior = p.interior, spawn = interior.spawn, stash = interior.stash, wardrobe = interior.wardrobe,
    owner = p.owner == P.citizenid, access = Properties.hasAccess(src, p.id),
  })
  lsmp.emit("rlx:propertyEntered", src, p.id, force)
  return true
end

-- quiet: no teleport (dead, logging out, entering another one).
function Properties.exit(src, quiet)
  src = Util.toInt(src)
  local id = src and Properties.inside[src]
  if not id then return false end
  Properties.inside[src] = nil
  local P = Players[src]
  if P then P:setMeta("property", nil) end
  -- Its storage closes behind them.
  if Stashes and Stashes.viewing[src] == "property:" .. id then
    Stashes.close(src)
    lsmp.emitClient(src, "rlx:stash:close")
  end
  if lsmp.playerExists(src) then
    Instances.leave(src, false)
    local p = Properties.list[id]
    if p and quiet ~= true then moveTo(src, p.entrance) end
    lsmp.emitClient(src, "rlx:propertyExited", id)
  end
  lsmp.emit("rlx:propertyExited", src, id)
  releaseInstance(id)
  return true
end

function Properties.playerProperty(src) return Properties.inside[Util.toInt(src) or -1] end

-- Back inside after a reconnection; otherwise out of the interior, at its door.
lsmp.on("rlx:playerLoaded", function(src)
  local P = Players[src]
  local id = P and P.metadata and P.metadata.property
  if not id or not enabled() then return end
  lsmp.createThread(function()
    lsmp.wait(1500)
    P = Players[src]
    if not P then return end
    local p = Properties.list[id]
    if p and (Properties.hasAccess(src, id) or p.owner == P.citizenid or not p.locked) and Properties.enter(src, id, { force = true, resume = true }) then return end
    P:setMeta("property", nil)
    if p then moveTo(src, p.entrance) else moveTo(src, Config.Spawn) end
  end)
end)

-- Leaving the game or the character: the instance is given back; the
-- "property" metadata stays (saved) to come back inside.
lsmp.on("rlx:playerUnloading", function(src)
  local id = Properties.inside[src]
  if not id then return end
  Properties.inside[src] = nil
  releaseInstance(id)
end)
lsmp.on("playerLeave", function(src)
  local id = Properties.inside[src]
  if id then Properties.inside[src] = nil; releaseInstance(id) end
end)

-- Respawned at the hospital: out of the instance, without going back to the door.
lsmp.on("rlx:playerRespawned", function(src) if Properties.inside[src] then Properties.exit(src, true) end end)

---------------------------------------------------------------------------

function Properties.init()
  if not enabled() then return end
  Properties.load()
end

lsmp.onCall("rlx:property:current", function(source)
  local id = Properties.inside[source]
  return id and Properties.get(id) or nil
end)

function Player:getProperties() return Properties.ofCharacter(self.citizenid) end
