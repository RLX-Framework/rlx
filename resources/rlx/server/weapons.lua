-- RLX (server): weapons as inventory items (Config.Weapons.mode = "items").
-- See shared/weapons.lua. The loadout methods keep working on top of the
-- items (addWeapon, hasWeapon, removeWeapon, getLoadout...): every resource
-- written for the loadout works unchanged.
--
--   xPlayer.addWeapon("pistol", 24)            -> true, serial (magazine filled, the rest as ammo items)
--   xPlayer.getWeapons()                       -> { { name, item, slot, serial, ammo, clip, durability, components, tint, equipped } }
--   xPlayer.getEquippedWeapon()                -> the one in hand, or nil
--   xPlayer.equipWeapon(slot) / xPlayer.unequipWeapon()
--   xPlayer.setWeaponDurability(slot, 50)      xPlayer.repairWeapon(slot)
--   xPlayer.addWeaponComponent(slot, "COMPONENT_AT_PI_SUPP_02")   xPlayer.removeWeaponComponent(slot, c)
--   xPlayer.setWeaponTint(slot, 2)
--   RLX.RegisterWeapon("weapon_x", { label, weight, kind = "gun", ammo = "ammo_pistol", clip = 12, wear = 0.1 })
--   RLX.GetWeaponRegistration(serial)  -> { serial, item, citizenid, name, registered } | nil  (the registry, for the police)
--   RLX.RegisterWeaponSerial(serial, citizenid, item)   RLX.UnregisterWeaponSerial(serial)
-- Events: rlx:weaponEquipped (source, item, serial), rlx:weaponUnequipped (source), rlx:weaponBroken (source, item, serial).

WeaponItems = {}

local function itemsMode() return Modules.on("weapons") and Config.Weapons and Config.Weapons.mode == "items" end
WeaponItems.enabled = itemsMode

---------------------------------------------------------------------------
-- Serial numbers and the weapon registry
---------------------------------------------------------------------------

-- Config.Weapons.serialFormat: L = letter, N = digit ("LLLNNNNNN" -> "KXR482913").
local LETTERS, DIGITS = "ABCDEFGHJKLMNPRSTUVWXYZ", "0123456789"
local function serial()
  local fmt = Config.Weapons.serialFormat or "LLLNNNNNN"
  local b = lsmp.randomBytes(#fmt)
  local out = {}
  for i = 1, #fmt do
    local c, x = fmt:sub(i, i), b:byte(i)
    if c == "L" then local k = x % #LETTERS + 1; out[i] = LETTERS:sub(k, k)
    elseif c == "N" then local k = x % #DIGITS + 1; out[i] = DIGITS:sub(k, k)
    else out[i] = c end
  end
  return table.concat(out)
end
WeaponItems.newSerial = serial

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_weapon_registry (
    serial VARCHAR(24) NOT NULL PRIMARY KEY,
    item VARCHAR(48) NOT NULL,
    citizenid VARCHAR(16) NOT NULL,
    registered BIGINT NOT NULL,
    KEY by_owner (citizenid)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]
DB.SQL.wreg_set = "INSERT INTO rlx_weapon_registry (serial, item, citizenid, registered) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE item = VALUES(item), citizenid = VALUES(citizenid), registered = VALUES(registered)"
DB.SQL.wreg_get = "SELECT r.serial, r.item, r.citizenid, r.registered, c.firstname, c.lastname FROM rlx_weapon_registry r LEFT JOIN rlx_characters c ON c.citizenid = r.citizenid WHERE r.serial = ?"
DB.SQL.wreg_delete = "DELETE FROM rlx_weapon_registry WHERE serial = ?"

function WeaponItems.registerSerial(s, citizenid, item)
  if type(s) ~= "string" or type(citizenid) ~= "string" then return false, "serial and citizenid expected" end
  local res, err = DB.run("wreg_set", { s:sub(1, 24), tostring(item or ""):sub(1, 48), citizenid, lsmp.nowMs() })
  return res ~= nil, err
end
function WeaponItems.unregisterSerial(s)
  local res, err = DB.run("wreg_delete", { tostring(s) })
  return res ~= nil and res.affectedRows > 0, err
end
function WeaponItems.registration(s)
  local rows = DB.run("wreg_get", { tostring(s) })
  local r = rows and rows[1]
  if not r then return nil end
  local name = (r.firstname and r.firstname ~= lsmp.null) and (r.firstname .. " " .. (r.lastname or "")) or nil
  return { serial = r.serial, item = r.item, citizenid = r.citizenid, name = name, registered = r.registered }
end

---------------------------------------------------------------------------
-- The catalog
---------------------------------------------------------------------------

-- "pistol", "WEAPON_PISTOL", "weapon_pistol" -> "weapon_pistol"
local function itemName(name)
  local n = Loadout.normalize(name)
  return n and n:lower() or nil
end
WeaponItems.itemName = itemName

local function defOf(item) return WeaponList[item] end
local function isThrowable(item) local w = WeaponList[item]; return w ~= nil and w.kind == "throwable" end

local function registerItem(item)
  local w = WeaponList[item]
  local ok, err = Registry.addItem(item, { label = w.label, weight = w.weight, unique = w.kind ~= "throwable", usable = true, close = true, weapon = true })
  if not ok then return false, err end
  Inventory.registerUsable(item, "rlx", function(src, info) WeaponItems.use(src, info) end)
  if w.ammo and not Registry.items[w.ammo] then
    Registry.addItem(w.ammo, { label = w.ammo, weight = 10, usable = true, close = true })
    Inventory.registerUsable(w.ammo, "rlx", function(src, i) WeaponItems.useAmmo(src, i) end)
  end
  Registry.changed("item", item)
  return true
end

-- A weapon the catalog does not know: added (item and weapon). Without a
-- kind, a weapon given by name only is a tool (no count): it always works.
function WeaponItems.register(item, def)
  item = itemName(item)
  if not item then return false, "invalid weapon" end
  def = type(def) == "table" and def or {}
  local kind = (def.kind == "gun" or def.kind == "melee" or def.kind == "throwable" or def.kind == "tool") and def.kind
    or (type(def.ammo) == "string" and "gun" or "tool")
  WeaponList[item] = { label = def.label or item:gsub("^weapon_", ""):upper(), weight = Util.toInt(def.weight) or 1000, kind = kind,
    ammo = kind == "gun" and def.ammo or nil, clip = Util.toInt(def.clip) or (kind == "gun" and 30 or nil), wear = Util.toNumber(def.wear) or 0 }
  if itemsMode() then return registerItem(item) end
  return true
end

local function isWeaponStack(st) return st and WeaponList[st.name] ~= nil end

local function stackBySerial(P, s)
  if not s then return nil end
  for i, st in ipairs(P.inventory) do
    if isWeaponStack(st) and type(st.metadata) == "table" and st.metadata.serial == s then return st, i end
  end
  return nil
end
local function stackByName(P, name)
  for i, st in ipairs(P.inventory) do if st.name == name then return st, i end end
  return nil
end

local function clipOf(w) return Util.clamp(Util.toInt(w and w.clip) or 30, 1, Config.Weapons.maxAmmo or 250) end

local function info(P, st, i)
  local md = st.metadata or {}
  local w = defOf(st.name) or {}
  local eq = P.weaponEquipped
  return { name = st.name:upper(), item = st.name, slot = i, label = (Registry.items[st.name] or {}).label or st.name, kind = w.kind,
    serial = md.serial, ammo = w.kind == "throwable" and st.count or (Util.toInt(md.ammo) or 0), clip = w.clip,
    durability = Util.toNumber(md.durability) or 100, components = md.components or {}, tint = Util.toInt(md.tint) or 0,
    equipped = eq ~= nil and ((md.serial and eq.serial == md.serial) or (eq.throwable and eq.item == st.name)) }
end

-- Every unique weapon gets its metadata (serial, ammo, durability) if it misses some.
local function ensureMeta(P, st)
  local w = defOf(st.name)
  if not w or w.kind == "throwable" then return false end
  if type(st.metadata) == "table" and st.metadata.serial then return false end
  local md = type(st.metadata) == "table" and Util.deepCopy(st.metadata) or {}
  md.serial = md.serial or serial()
  if w.kind == "gun" then md.ammo = math.min(Util.toInt(md.ammo) or 0, clipOf(w)) end
  md.durability = Util.toNumber(md.durability) or 100
  md.owner = nil
  st.metadata = md
  return true
end

---------------------------------------------------------------------------
-- In hand
---------------------------------------------------------------------------

-- Config.Weapons.equipInVehicle: "always", "passengers" (not the driver), "never".
local function vehicleSeat(src)
  local ped = lsmp.getPlayerPed(src)
  local get = Util.api("getVehiclePedIsIn")
  if not ped or ped == 0 or not get then return nil end
  local ok, veh = pcall(get, ped)
  if not ok or not veh or veh == 0 then return nil end
  local seatOf = Util.api("getPedInVehicleSeat")
  if seatOf then
    for seat = 0, 15 do
      local okS, p = pcall(seatOf, veh, seat)
      if okS and p == ped then return veh, seat end
    end
  end
  return veh, nil
end

local function sendEquip(P, st)
  local w = defOf(st.name) or {}
  local md = st.metadata or {}
  local ammo
  if w.kind == "throwable" then ammo = st.count
  elseif w.kind == "gun" then ammo = Util.toInt(md.ammo) or 0
  else ammo = -1 end -- melee, tools: no count
  lsmp.emitClient(P.source, "rlx:weaponEquip", {
    weapon = st.name:upper(), serial = md.serial or st.name, ammo = ammo, kind = w.kind or "tool", clip = w.clip or 0,
    components = type(md.components) == "table" and md.components or {}, tint = Util.toInt(md.tint) or 0,
  })
end

-- (No message: the player sees the weapon go. silent is kept for old callers.)
function WeaponItems.unequip(P, silent)
  if not P or not P.weaponEquipped then return false end
  -- The client's last count, sent as it puts the weapon away, still counts.
  P.weaponLast = { eq = P.weaponEquipped, at = lsmp.nowMs() }
  P.weaponEquipped = nil
  lsmp.emitClient(P.source, "rlx:weaponEquip", false)
  P:inventoryChanged()
  lsmp.emit("rlx:weaponUnequipped", P.source)
  return true
end

function WeaponItems.equip(P, slot)
  local st = P.inventory[Util.toInt(slot) or -1]
  if not isWeaponStack(st) then return false, E("weapon_not_found") end
  local w = defOf(st.name)
  if ensureMeta(P, st) then P:markDirty(true) end
  local md = st.metadata or {}
  local key = md.serial or st.name
  -- Using the one in hand again: put away.
  if P.weaponEquipped and P.weaponEquipped.serial == key then return WeaponItems.unequip(P) end
  if P:isDead() then return false end
  local mode = Config.Weapons.equipInVehicle or "passengers"
  if mode ~= "always" then
    local veh, seat = vehicleSeat(P.source)
    if veh and (mode == "never" or seat == 0) then return false, E("weapon_not_driving") end
  end
  if Config.Weapons.durability and w.kind ~= "throwable" and (Util.toNumber(md.durability) or 100) <= 0 then return false, E("weapon_broken") end
  local data, why = Hooks.run("equipWeapon", { source = P.source, item = st.name, serial = md.serial, slot = slot }, { "item", "serial", "slot" })
  if not data then return false, why or E("refused") end
  P.weaponEquipped = { serial = key, item = st.name, throwable = w.kind == "throwable" or nil }
  sendEquip(P, st)
  P:inventoryChanged()
  lsmp.emit("rlx:weaponEquipped", P.source, st.name, md.serial)
  return true
end

function WeaponItems.use(src, itemInfo)
  local P = Players[src]
  if not P or type(itemInfo) ~= "table" then return end
  local ok, why = WeaponItems.equip(P, itemInfo.slot)
  if not ok and why then P:showNotification(why, "error") end
end

-- Reloading the gun in hand: the magazine is filled from the ammo items.
-- (R in game, or using an ammo item.) -> rounds loaded, or nil and why.
function WeaponItems.reload(P)
  local eq = P and P.weaponEquipped
  local st, slot = eq and stackBySerial(P, eq.serial)
  local w = st and defOf(st.name)
  if not st or not w or w.kind ~= "gun" then return nil, E("weapon_need_in_hand") end
  local md = Util.deepCopy(st.metadata)
  local need = clipOf(w) - (Util.toInt(md.ammo) or 0)
  if need <= 0 then return nil, E("weapon_full") end
  local have = P:getItemCount(w.ammo)
  if have <= 0 then return nil, E("weapon_no_ammo") end
  local take = math.min(need, have)
  if not P:removeItem(w.ammo, take) then return nil, E("weapon_no_ammo") end
  st, slot = stackBySerial(P, eq.serial)
  if not st then return nil end
  md.ammo = (Util.toInt(md.ammo) or 0) + take
  P:setItemMetadata(slot, md)
  lsmp.emitClient(P.source, "rlx:weaponAmmo", md.serial, md.ammo, true)
  return take
end

function WeaponItems.useAmmo(src, itemInfo)
  local P = Players[src]
  if not P then return end
  local eq = P.weaponEquipped
  local st = eq and stackBySerial(P, eq.serial)
  local w = st and defOf(st.name)
  if not w or w.kind ~= "gun" then return P:showNotification(L("weapon_need_in_hand"), "error") end
  if w.ammo ~= itemInfo.name then return P:showNotification(L("weapon_wrong_ammo"), "error") end
  -- Full magazine, no rounds left: nothing happens, like in the game.
  WeaponItems.reload(P)
end

lsmp.onClient("rlx:weaponReload", function(source)
  local P = Players[source]
  if not P or not itemsMode() then return end
  WeaponItems.reload(P)
end)

-- A gun: the game holds its magazine and, as reserve, the ammo items. The
-- client reports what is left (total, magazine): the rounds used come out of
-- the ammo items, the magazine is kept. Only down: a client cannot add rounds.
local function gunReport(P, st, slot, w, total, clip)
  local md = Util.deepCopy(st.metadata)
  local before = Util.toInt(md.ammo) or 0
  local spare = w.ammo and P:getItemCount(w.ammo) or 0
  local expected = before + spare
  total = math.max(0, math.min(total, expected))
  local newClip = Util.clamp(Util.toInt(clip) or before, 0, math.min(clipOf(w), total))
  local newSpare = total - newClip
  if newSpare > spare then newSpare = spare; newClip = total - spare end
  local fired = expected - total
  if newClip == before and newSpare == spare then return end
  md.ammo = newClip
  if fired > 0 and Config.Weapons.durability and (w.wear or 0) > 0 then
    md.durability = math.max(0, math.floor(((Util.toNumber(md.durability) or 100) - fired * w.wear) * 100 + 0.5) / 100)
  end
  P:setItemMetadata(slot, md)
  if spare - newSpare > 0 then P:removeItem(w.ammo, spare - newSpare) end
  -- Not what the client counted (clamped): tell it.
  if newClip ~= Util.toInt(clip) then lsmp.emitClient(P.source, "rlx:weaponAmmo", md.serial, newClip) end
  if Config.Weapons.durability and (md.durability or 100) <= 0 then
    lsmp.emit("rlx:weaponBroken", P.source, st.name, md.serial)
    P:showNotification(L("weapon_broke"), "error")
    WeaponItems.unequip(P, true)
  end
end

-- The client reports what is left: a gun its total and magazine, a throwable
-- the throws left, a tool with wear its number of uses. It only goes down.
lsmp.onClient("rlx:weaponShots", function(source, key, left, clip)
  local P = Players[source]
  if not P or not itemsMode() then return end
  local eq = P.weaponEquipped
  if not eq or eq.serial ~= key then
    -- Just put away (the client reports as it puts it away): 3 s of grace.
    local last = P.weaponLast
    if not (last and last.eq and last.eq.serial == key and lsmp.nowMs() - last.at < 3000) then return end
    eq = last.eq
  end
  left = Util.toInt(left)
  if not left or left < 0 then return end
  if eq.throwable then
    local have = P:getItemCount(eq.item)
    if left < have then P:removeItem(eq.item, have - left) end
    if P:getItemCount(eq.item) <= 0 then WeaponItems.unequip(P, true) end
    return
  end
  local st, slot = stackBySerial(P, key)
  if not st then return end
  local w = defOf(st.name) or {}
  if w.kind == "gun" then return gunReport(P, st, slot, w, left, clip) end
  local md = Util.deepCopy(st.metadata)
  local shots = left -- tools with wear: the client counts the uses
  if shots == 0 then return end
  if Config.Weapons.durability and (w.wear or 0) > 0 then
    md.durability = math.max(0, math.floor(((Util.toNumber(md.durability) or 100) - shots * w.wear) * 100 + 0.5) / 100)
  end
  P:setItemMetadata(slot, md)
  if Config.Weapons.durability and (md.durability or 100) <= 0 then
    lsmp.emit("rlx:weaponBroken", source, st.name, key)
    P:showNotification(L("weapon_broke"), "error")
    WeaponItems.unequip(P, true)
  end
end)

-- The weapon in hand left the inventory (given, stored, dropped, seized): put
-- away. A throwable: the client is told how many are left.
lsmp.on("rlx:itemRemoved", function(src, name)
  local P = Players[src]
  local eq = P and P.weaponEquipped
  if not eq or eq.item ~= name then return end
  if eq.throwable then
    local n = P:getItemCount(name)
    if n <= 0 then WeaponItems.unequip(P, true) else lsmp.emitClient(src, "rlx:weaponAmmo", eq.serial, n) end
  elseif not stackBySerial(P, eq.serial) then
    WeaponItems.unequip(P, true)
  end
end)
lsmp.on("rlx:itemAdded", function(src, name)
  local P = Players[src]
  local eq = P and P.weaponEquipped
  if eq and eq.throwable and eq.item == name then lsmp.emitClient(src, "rlx:weaponAmmo", eq.serial, P:getItemCount(name)) end
end)
lsmp.on("rlx:inventoryCleared", function(src) local P = Players[src]; if P then WeaponItems.unequip(P, true) end end)

---------------------------------------------------------------------------
-- The loadout methods, on top of the items
---------------------------------------------------------------------------

local function first(P, name)
  local item = itemName(name)
  if not item then return nil end
  local best, bestI
  for i, st in ipairs(P.inventory) do
    if st.name == item then
      local md = type(st.metadata) == "table" and st.metadata or {}
      -- The one in hand first.
      if P.weaponEquipped and P.weaponEquipped.serial == (md.serial or st.name) then return st, i end
      if not best then best, bestI = st, i end
    end
  end
  return best, bestI
end

local Methods = {}

-- addWeapon(name, ammo, metadata): a gun gets its magazine filled, the rest
-- of `ammo` as ammo items; a throwable: `ammo` items (at least 1). The serial
-- is written in the registry under the character (metadata.register = false: not).
function Methods.addWeapon(self, name, ammo, metadata)
  local item = itemName(name)
  if not item then return false, "invalid weapon" end
  if not WeaponList[item] then
    WeaponItems.register(item)
    lsmp.warn("[RLX] weapon " .. item .. " is not in shared/weapons.lua: added as a tool (no ammo count). Add it to the list for its ammo.")
  end
  local w = WeaponList[item]
  ammo = math.max(0, Util.toInt(ammo) or 0)
  local data, why = Hooks.run("addWeapon", { source = self.source, weapon = item:upper(), ammo = ammo }, { "weapon" })
  if not data then return false, why or E("refused") end
  ammo = math.max(0, Util.toInt(data.ammo) or ammo)
  if w.kind == "throwable" then
    local ok, err = self:addItem(item, math.max(1, ammo))
    if ok then lsmp.emit("rlx:weaponAdded", self.source, item:upper(), math.max(1, ammo)) end
    return ok, err
  end
  local md = type(metadata) == "table" and Util.deepCopy(metadata) or {}
  local register = md.register ~= false and Config.Weapons.registry ~= false
  md.register, md.owner = nil, nil
  md.serial = md.serial or serial()
  md.durability = Util.toNumber(md.durability) or 100
  local spare = 0
  if w.kind == "gun" then
    md.ammo = math.min(ammo, clipOf(w))
    spare = ammo - md.ammo
  end
  local ok, err = self:addItem(item, 1, md)
  if not ok then return false, err end
  if spare > 0 and w.ammo then self:addItem(w.ammo, spare) end
  if register and w.kind == "gun" then lsmp.createThread(function() WeaponItems.registerSerial(md.serial, self.citizenid, item) end) end
  lsmp.emit("rlx:weaponAdded", self.source, item:upper(), md.ammo or 0, md.serial)
  return true, md.serial
end

function Methods.removeWeapon(self, name)
  local st, i = first(self, name)
  if not st then return false, E("weapon_not_found") end
  local data, why = Hooks.run("removeWeapon", { source = self.source, weapon = st.name:upper() }, { "weapon" })
  if not data then return false, why or E("refused") end
  local ok, err = self:removeItem(st.name, isThrowable(st.name) and st.count or 1, i)
  if ok then lsmp.emit("rlx:weaponRemoved", self.source, st.name:upper()) end
  return ok, err
end

function Methods.hasWeapon(self, name)
  local st = first(self, name)
  if not st then return false end
  if isThrowable(st.name) then return true, st.count end
  return true, Util.toInt(type(st.metadata) == "table" and st.metadata.ammo) or 0
end

function Methods.getWeaponAmmo(self, name)
  local has, ammo = Methods.hasWeapon(self, name)
  return has and ammo or 0
end

-- The rounds in the magazine (at most its size).
function Methods.setWeaponAmmo(self, name, ammo)
  local st, i = first(self, name)
  ammo = Util.toInt(ammo)
  if not st then return false, E("weapon_not_found") end
  if not ammo or ammo < 0 then return false, "invalid ammo" end
  local w = defOf(st.name)
  if w.kind ~= "gun" then return false, "no magazine" end
  ensureMeta(self, st)
  local md = Util.deepCopy(st.metadata)
  md.ammo = math.min(clipOf(w), ammo)
  local ok, err = self:setItemMetadata(i, md)
  if ok and self.weaponEquipped and self.weaponEquipped.serial == md.serial then lsmp.emitClient(self.source, "rlx:weaponAmmo", md.serial, md.ammo) end
  return ok, err
end

-- Ammo for a weapon: given as ammo ITEMS of its type (the spare rounds).
function Methods.addWeaponAmmo(self, name, ammo)
  local item = itemName(name)
  local w = item and defOf(item)
  ammo = Util.toInt(ammo) or 0
  if not w then return false, E("weapon_not_found") end
  if ammo <= 0 then return true end
  if w.kind == "throwable" then return self:addItem(item, ammo) end
  if not w.ammo then return false, "no ammo" end
  return self:addItem(w.ammo, ammo)
end

function Methods.removeAllWeapons(self)
  local kept, any = {}, false
  for _, st in ipairs(self.inventory) do
    if isWeaponStack(st) then any = true; Identity.gone(st, self.citizenid) else kept[#kept + 1] = st end
  end
  if not any then return true end
  self.inventory = kept
  WeaponItems.unequip(self, true)
  self:inventoryChanged()
  lsmp.emit("rlx:weaponsCleared", self.source)
  return true
end

function Methods.getWeapons(self)
  local out = {}
  for i, st in ipairs(self.inventory) do if isWeaponStack(st) then out[#out + 1] = info(self, st, i) end end
  return out
end
Methods.getLoadout = Methods.getWeapons

function Methods.getEquippedWeapon(self)
  local eq = self.weaponEquipped
  if not eq then return nil end
  local st, i
  if eq.throwable then st, i = stackByName(self, eq.item) else st, i = stackBySerial(self, eq.serial) end
  return st and info(self, st, i) or nil
end

function Methods.equipWeapon(self, slot) return WeaponItems.equip(self, slot) end
function Methods.unequipWeapon(self) return WeaponItems.unequip(self, true) end

local function editMeta(self, slot, fn)
  slot = Util.toInt(slot)
  local st = slot and self.inventory[slot]
  if not isWeaponStack(st) or isThrowable(st.name) then return false, E("weapon_not_found") end
  ensureMeta(self, st)
  local md = Util.deepCopy(st.metadata)
  fn(md)
  local ok, err = self:setItemMetadata(slot, md)
  if ok and self.weaponEquipped and self.weaponEquipped.serial == md.serial then sendEquip(self, self.inventory[slot]) end
  return ok, err
end

function Methods.setWeaponDurability(self, slot, v)
  return editMeta(self, slot, function(md) md.durability = Util.clamp(Util.toNumber(v) or 100, 0, 100) end)
end
function Methods.repairWeapon(self, slot) return Methods.setWeaponDurability(self, slot, 100) end
function Methods.addWeaponComponent(self, slot, component)
  if type(component) ~= "string" or not component:match("^[%w_]+$") then return false, "invalid component" end
  return editMeta(self, slot, function(md)
    md.components = type(md.components) == "table" and md.components or {}
    for _, c in ipairs(md.components) do if c == component:upper() then return end end
    md.components[#md.components + 1] = component:upper()
  end)
end
function Methods.removeWeaponComponent(self, slot, component)
  return editMeta(self, slot, function(md)
    local kept = {}
    for _, c in ipairs(type(md.components) == "table" and md.components or {}) do if c ~= tostring(component):upper() then kept[#kept + 1] = c end end
    md.components = kept
  end)
end
function Methods.setWeaponTint(self, slot, tint)
  return editMeta(self, slot, function(md) md.tint = Util.clamp(Util.toInt(tint) or 0, 0, 32) end)
end

-- In loadout mode, the new methods still answer (from the loadout list).
local LoadoutCompat = {
  getWeapons = function(self)
    local out = {}
    for i, w in ipairs(self:getLoadout()) do out[i] = { name = w.name, item = w.name:lower(), ammo = w.ammo, durability = 100, components = {}, tint = 0, equipped = false } end
    return out
  end,
  getEquippedWeapon = function() return nil end,
}

function WeaponItems.install()
  if itemsMode() then
    for name, fn in pairs(Methods) do Player[name] = fn end
    for item in pairs(WeaponList) do
      Inventory.registerUsable(item, "rlx", function(src, i) WeaponItems.use(src, i) end)
    end
    for item in pairs(AmmoList) do
      Inventory.registerUsable(item, "rlx", function(src, i) WeaponItems.useAmmo(src, i) end)
    end
  else
    for name, fn in pairs(LoadoutCompat) do Player[name] = fn end
  end
end
WeaponItems.install()

-- Loading a character: weapons of the loadout become items (switch from
-- "loadout" to "items"); every weapon gets its metadata; a magazine fuller
-- than the weapon holds (older RLX) gives its extra rounds back as items.
function WeaponItems.migrate(P)
  if not P or not itemsMode() then return end
  local changed = false
  local spare = {}
  for _, st in ipairs(P.inventory) do
    if isWeaponStack(st) then
      if ensureMeta(P, st) then changed = true end
      local w = defOf(st.name)
      if w.kind == "gun" and type(st.metadata) == "table" then
        if st.metadata.owner then st.metadata.owner = nil; changed = true end
        local a, c = Util.toInt(st.metadata.ammo) or 0, clipOf(w)
        if a > c then st.metadata.ammo = c; spare[w.ammo] = (spare[w.ammo] or 0) + (a - c); changed = true end
      end
    end
  end
  for ammoItem, n in pairs(spare) do P:addItem(ammoItem, n) end
  local old = P.metadata.loadout
  if type(old) == "table" and #old > 0 then
    for _, w in ipairs(old) do Methods.addWeapon(P, w.name, w.ammo) end
    P:setMeta("loadout", lsmp.json.array({}))
    changed = true
    lsmp.log(("[RLX] %s: %d weapon(s) of the loadout turned into items"):format(P.citizenid, #old))
  end
  if changed then P:markDirty(true); P:inventoryChanged() end
end
lsmp.on("rlx:playerLoaded", function(src) WeaponItems.migrate(Players[src]) end)

lsmp.on("rlx:playerUnloading", function(src) local P = Players[src]; if P then P.weaponEquipped = nil end end)
