-- RLX: the character's weapons (loadout module). Kept in the metadata:
-- metadata.loadout = { { name = "WEAPON_PISTOL", ammo = 48 }, ... }.
-- The client gives them back to the character on spawn and on every change,
-- and reports the ammo fired (the server only accepts decreases).

Loadout = {}

local function enabled() return Modules.on("weapons") end

-- "pistol", "weapon_pistol" -> "WEAPON_PISTOL"; nil if the name is invalid.
function Loadout.normalize(name)
  if type(name) ~= "string" then return nil end
  name = name:upper()
  if not name:match("^WEAPON_") and not name:match("^GADGET_") then name = "WEAPON_" .. name end
  if not name:match("^[A-Z0-9_]+$") or #name > 48 then return nil end
  return name
end

local function list(P)
  local l = P.metadata.loadout
  if type(l) ~= "table" then return {} end
  return l
end

local function store(P, l)
  local ok, err = P:setMeta("loadout", lsmp.json.array(l))
  if ok then P:markDirty(true) end
  return ok, err
end

function Player:getLoadout() return Util.deepCopy(list(self)) end

function Player:hasWeapon(name)
  name = Loadout.normalize(name)
  for _, w in ipairs(list(self)) do if w.name == name then return true, w.ammo end end
  return false
end

function Player:getWeaponAmmo(name)
  local has, ammo = self:hasWeapon(name)
  return has and ammo or 0
end

function Player:addWeapon(name, ammo)
  if not enabled() then return false, "loadout module disabled" end
  name = Loadout.normalize(name)
  if not name then return false, "invalid weapon" end
  ammo = math.max(0, math.min(Config.Loadout.maxAmmo, Util.toInt(ammo) or 0))
  local data, why = Hooks.run("addWeapon", { source = self.source, weapon = name, ammo = ammo }, { "weapon" })
  if not data then return false, why or E("refused") end
  ammo = math.max(0, math.min(Config.Loadout.maxAmmo, Util.toInt(data.ammo) or 0))
  local l = Util.deepCopy(list(self))
  local found = false
  for _, w in ipairs(l) do
    if w.name == name then w.ammo = math.min(Config.Loadout.maxAmmo, w.ammo + ammo); found = true end
  end
  if not found then l[#l + 1] = { name = name, ammo = ammo } end
  local ok, err = store(self, l)
  if ok then lsmp.emit("rlx:weaponAdded", self.source, name, ammo) end
  return ok, err
end

function Player:removeWeapon(name)
  name = Loadout.normalize(name)
  local l, kept, found = list(self), {}, false
  for _, w in ipairs(l) do
    if w.name == name then found = true else kept[#kept + 1] = Util.deepCopy(w) end
  end
  if not found then return false, "weapon not found" end
  local data, why = Hooks.run("removeWeapon", { source = self.source, weapon = name }, { "weapon" })
  if not data then return false, why or E("refused") end
  local ok, err = store(self, kept)
  if ok then lsmp.emit("rlx:weaponRemoved", self.source, name) end
  return ok, err
end

function Player:setWeaponAmmo(name, ammo)
  name = Loadout.normalize(name)
  ammo = Util.toInt(ammo)
  if not ammo or ammo < 0 then return false, "invalid ammo" end
  local l = Util.deepCopy(list(self))
  for _, w in ipairs(l) do
    if w.name == name then
      w.ammo = math.min(Config.Loadout.maxAmmo, ammo)
      return store(self, l)
    end
  end
  return false, "weapon not found"
end

function Player:addWeaponAmmo(name, ammo)
  return self:setWeaponAmmo(name, self:getWeaponAmmo(name) + (Util.toInt(ammo) or 0))
end

function Player:removeAllWeapons()
  if #list(self) == 0 then return true end
  local ok, err = store(self, {})
  if ok then lsmp.emit("rlx:weaponsCleared", self.source) end
  return ok, err
end

-- Ammo reported by the client: only decreases count, and the
-- loadout is not sent back to the client (it is already up to date).
lsmp.onClient("rlx:ammo", function(source, report)
  local P = Players[source]
  if not P or type(report) ~= "table" then return end
  local changed = false
  for _, w in ipairs(list(P)) do
    local n = Util.toInt(report[w.name])
    if n and n >= 0 and n < w.ammo then w.ammo = n; changed = true end
  end
  if changed then P:markDirty() end
end)
