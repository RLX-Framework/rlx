-- RLX: offline characters (boss menus, admin, delayed payments).
-- If the character is in game, these functions go through their xPlayer;
-- otherwise they write to the database. During a write, the character cannot
-- be loaded (Characters.alone).
-- They all wait for the database.

Offline = {}

DB.SQL.employees = "SELECT id, citizenid, firstname, lastname, job_grade, last_played FROM rlx_characters WHERE job = ? AND deleted = 0 ORDER BY job_grade DESC, lastname, firstname"
DB.SQL.gang_members = "SELECT id, citizenid, firstname, lastname, gang_grade, last_played FROM rlx_characters WHERE gang = ? AND deleted = 0 ORDER BY gang_grade DESC, lastname, firstname"
DB.SQL.char_set_job = "UPDATE rlx_characters SET job = ?, job_grade = ? WHERE citizenid = ? AND deleted = 0"
DB.SQL.char_set_gang = "UPDATE rlx_characters SET gang = ?, gang_grade = ? WHERE citizenid = ? AND deleted = 0"
DB.SQL.char_things_get = "SELECT id, accounts, inventory FROM rlx_characters WHERE citizenid = ? AND deleted = 0"
DB.SQL.char_accounts_set = "UPDATE rlx_characters SET accounts = ? WHERE id = ?"
DB.SQL.char_things_set = "UPDATE rlx_characters SET accounts = ?, inventory = ? WHERE id = ?"

-- { charId, citizenid, lsmpId, firstname, lastname, online = source|nil }
function Offline.getCharacter(citizenid)
  local src = PlayerByCitizen[citizenid]
  local rows, err = DB.run("char_by_citizenid", { tostring(citizenid) })
  if not rows then return nil, err end
  local r = rows[1]
  if not r then return nil end
  return { charId = r.id, citizenid = citizenid, lsmpId = r.lsmp_id, firstname = r.firstname, lastname = r.lastname, online = src }
end

-- The database, corrected by the players in game (their job may have changed
-- since the last save: hired, fired, promoted just now).
local function members(sql, name, gradeKey)
  local rows, err = DB.run(sql, { tostring(name) })
  if not rows then return nil, err end
  local isJob = gradeKey == "job_grade"
  local out, seen = {}, {}
  for _, r in ipairs(rows) do
    local src = PlayerByCitizen[r.citizenid]
    local P = src and Players[src]
    local current = P and (isJob and P.job or P.gang)
    if not P or current == name then
      seen[r.citizenid] = true
      out[#out + 1] = {
        charId = r.id, citizenid = r.citizenid, name = r.firstname .. " " .. r.lastname,
        grade = P and (isJob and P.jobGrade or P.gangGrade) or r[gradeKey],
        online = src, lastPlayed = r.last_played,
      }
    end
  end
  for src, P in pairs(Players) do
    if not seen[P.citizenid] and (isJob and P.job or P.gang) == name then
      out[#out + 1] = {
        charId = P.charId, citizenid = P.citizenid, name = P:getName(),
        grade = isJob and P.jobGrade or P.gangGrade, online = src, lastPlayed = lsmp.nowMs(),
      }
    end
  end
  table.sort(out, function(a, b)
    if a.grade ~= b.grade then return a.grade > b.grade end
    return a.name < b.name
  end)
  return out
end

-- The employees of a job (in game or not).
function Offline.getEmployees(job) return members("employees", job, "job_grade") end
function Offline.getGangMembers(gang) return members("gang_members", gang, "gang_grade") end

local function guarded(citizenid, fn)
  local c, err = Offline.getCharacter(citizenid)
  if not c then return false, err or E("char_not_found") end
  -- They may have joined or left while the database answered: asked again now.
  local function online() return PlayerByCitizen[citizenid] and Players[PlayerByCitizen[citizenid]] or nil end
  local P = online()
  if P then return fn(c, P) end
  local ok, a, b = pcall(Characters.alone, c.charId, function() return fn(c, online()) end)
  if not ok then return false, tostring(a) end
  if a == nil then return false, b end
  return a, b
end
Offline.guarded = guarded

---------------------------------------------------------------------------
-- What a character out of the game owns
---------------------------------------------------------------------------

-- The accounts and the inventory of a character out of the game, with the rules of the
-- ones in game (weight, room, item numbers). Changed in memory; A:op() is the query that saves
-- it, to run in the same transaction as the rest.
local Absent = {}
Absent.__index = Absent
-- RLX's own methods, whatever a resource overrides later for the players in game.
for _, m in ipairs({ "getItemCount", "getWeight", "canCarryItem", "getInventory", "rawInventory" }) do Absent[m] = Player[m] end

-- To be called alone (guarded, or Characters.alone).
function Offline.open(citizenid)
  local rows, err = DB.run("char_things_get", { citizenid })
  if not rows then return nil, err end
  local r = rows[1]
  if not r then return nil, E("char_not_found") end
  local A = setmetatable({
    id = r.id, citizenid = citizenid, accounts = DB.decode(r.accounts, {}), maxWeight = Config.Inventory.maxWeight,
    saved = { accounts = r.accounts, inventory = r.inventory },
  }, Absent)
  A.inventory = Identity.load(Inventory.read(DB.decode(r.inventory, {})), citizenid)
  Inventory.fixPositions(A)
  return A
end

function Absent:inventoryChanged() self.itemsChanged = true end

local function itemsOff() return not Modules.on("inventory") and "module_disabled:inventory" or nil end

function Absent:addItem(name, count, metadata)
  if itemsOff() then return false, itemsOff() end
  return Inventory.add(self, name, count, metadata, function(data)
    data.citizenid = self.citizenid
    return Hooks.run("addItemOffline", data, { "citizenid", "item" })
  end)
end

function Absent:removeItem(name, count, which)
  if itemsOff() then return false, itemsOff() end
  return Inventory.remove(self, name, count, which, function(data)
    data.citizenid = self.citizenid
    return Hooks.run("removeItemOffline", data, { "citizenid", "item", "slot", "metadata" })
  end)
end

-- The new balance after a change, or nil and the reason. Cash is in the pockets: what the
-- account does not hold is taken there; cash received waits in the account and becomes
-- banknotes when they come back (never refused for its weight).
function Absent:changeMoney(account, amount)
  local balance = Util.toInt(self.accounts[account]) or 0
  local item = Player.moneyItem(account)
  local pockets = item and self:getItemCount(item) or 0
  local new = balance + pockets + amount
  if new < 0 and not Registry.accounts[account].allowNegative then return nil, E("not_enough_money") end
  local fromPockets = math.min(pockets, math.max(0, -(balance + amount)))
  self.accounts[account] = balance + amount + fromPockets
  self.moneyChanged = true
  if fromPockets > 0 then
    Inventory.takeFrom(self.inventory, item, fromPockets, nil, self.citizenid)
    self:inventoryChanged()
  end
  return new
end

-- The query that saves what changed, or nil.
function Absent:op()
  if not self.itemsChanged and not self.moneyChanged then return nil end
  local accounts = self.moneyChanged and DB.encode(self.accounts) or self.saved.accounts
  if not self.itemsChanged then
    if accounts == self.saved.accounts then return nil end
    return { q = "char_accounts_set", p = { accounts, self.id }, min = 1 }
  end
  local inventory = DB.encode(lsmp.json.array(self:rawInventory()))
  if accounts == self.saved.accounts and inventory == self.saved.inventory then return nil end
  return { q = "char_things_set", p = { accounts, inventory, self.id }, min = 1 }
end

function Offline.setJob(citizenid, job, grade)
  local def = Registry.jobs[job]
  if not def then return false, E("cmd_bad_job", tostring(job)) end
  grade = Util.toInt(grade) or def.gradeList[1].grade
  if not def.grades[grade] then return false, E("cmd_bad_grade", grade) end
  return guarded(citizenid, function(c, P)
    if P then return P:setJob(job, grade) end
    local res, err = DB.run("char_set_job", { job, grade, citizenid })
    if not res then return false, err end
    lsmp.emit("rlx:offlineJobChanged", citizenid, job, grade)
    return res.affectedRows > 0
  end)
end

function Offline.setGang(citizenid, gang, grade)
  local def = Registry.gangs[gang]
  if not def then return false, E("cmd_bad_gang", tostring(gang)) end
  grade = Util.toInt(grade) or def.gradeList[1].grade
  if not def.grades[grade] then return false, E("cmd_bad_grade", grade) end
  return guarded(citizenid, function(c, P)
    if P then return P:setGang(gang, grade) end
    local res, err = DB.run("char_set_gang", { gang, grade, citizenid })
    if not res then return false, err end
    return res.affectedRows > 0
  end)
end

-- One step of a transaction: the xPlayer if they are in game, the save otherwise.
local function single(...)
  local ok, err = Transact.run({ table.pack(...) })
  if not ok then return false, err end
  return true
end

-- positive amount: adds; negative: removes (refused if the balance is not enough).
function Offline.addAccountMoney(citizenid, account, amount, reason)
  amount = Util.toInt(amount)
  if not amount or not Registry.accounts[account] then return false, E("invalid_amount") end
  return single(amount >= 0 and "addAccountMoney" or "removeAccountMoney", tostring(citizenid), account, math.abs(amount), reason)
end

-- which: as in xPlayer.removeItem (a stack number, metadata, or an item number).
function Offline.addItem(citizenid, name, count, metadata)
  if itemsOff() then return false, itemsOff() end
  return single("addItem", tostring(citizenid), name, count, metadata)
end
function Offline.removeItem(citizenid, name, count, which)
  if itemsOff() then return false, itemsOff() end
  return single("removeItem", tostring(citizenid), name, count, which)
end

-- The inventory of a character, in game or not. Reading only.
function Offline.getInventory(citizenid)
  if itemsOff() then return nil, itemsOff() end
  local list, err = guarded(citizenid, function(_, P)
    if P then return P:getInventory() end
    local rows, err = DB.run("char_things_get", { citizenid })
    if not rows or not rows[1] then return nil, err or E("char_not_found") end
    local A = setmetatable({ citizenid = citizenid, inventory = Inventory.read(DB.decode(rows[1].inventory, {})) }, Absent)
    Inventory.fixPositions(A)
    return A:getInventory()
  end)
  if not list then return nil, err end
  return list
end
