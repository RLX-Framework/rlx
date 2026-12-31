-- RLX: the loaded player (xPlayer). One object per player who chose a
-- character. Other resources handle it with lib/rlx.lua
-- (RLX.GetPlayer(source)): same method names.
--
-- Every change: checked, submitted to hooks (server/hooks.lua),
-- sent to the player's client ("rlx:sync"), announced by a local event
-- ("rlx:moneyChanged", "rlx:jobChanged"...), then saved.

Players = {}          -- [source] = Player
PlayerByChar = {}     -- [charId] = source
PlayerByCitizen = {}  -- [citizenid] = source

Player = {}
Player.__index = Player

local function now() return lsmp.nowMs() end

-- A valid job or gang (otherwise the default one), and a grade that exists.
local function resolveGroup(store, name, grade, fallback)
  local g = store[name]
  if not g then
    g = store[fallback.name]
    grade = fallback.grade
  end
  if not g then return name, grade end
  if not g.grades[grade] then grade = g.gradeList[1].grade end
  return g.name, grade
end

function Player.new(src, row, info)
  local self = setmetatable({}, Player)
  self.source = src
  self.lsmpId = info.lsmpId
  self.guest = info.guest == true
  self.license = info.lsmpId and ("lsmp:" .. info.lsmpId) or ("guest:" .. src)
  self.accountName = info.name
  self.charId = row.id
  self.citizenid = row.citizenid
  self.slot = row.slot
  self.firstname = row.firstname
  self.lastname = row.lastname
  self.dob = row.dob
  self.sex = row.sex
  self.height = row.height
  self.created = row.created

  -- Accounts: every one in the registry, at 0 if missing.
  local saved = type(row.accounts) == "table" and row.accounts or {}
  self.accounts = {}
  for _, name in ipairs(Registry.accountOrder) do
    self.accounts[name] = Util.toInt(saved[name]) or 0
  end
  -- An account removed from the config is kept as is (nothing is lost).
  for name, v in pairs(saved) do
    if self.accounts[name] == nil and Util.toInt(v) then self.accounts[name] = Util.toInt(v) end
  end

  self.job, self.jobGrade = resolveGroup(Registry.jobs, row.job, Util.toInt(row.job_grade) or 0, Config.DefaultJob)
  self.gang, self.gangGrade = resolveGroup(Registry.gangs, row.gang, Util.toInt(row.gang_grade) or 0, Config.DefaultGang)
  -- On connection: the job's default duty (always on duty
  -- for a job without duty).
  local jobDef = Registry.jobs[self.job]
  self.onDuty = jobDef ~= nil and ((not jobDef.duty) or jobDef.defaultDuty)

  self.inventory = {}
  if type(row.inventory) == "table" then
    for _, st in ipairs(row.inventory) do
      if type(st) == "table" and Util.isName(st.name) and (Util.toInt(st.count) or 0) > 0 then
        local md = st.metadata
        if type(md) ~= "table" or next(md) == nil then md = nil end
        self.inventory[#self.inventory + 1] = { name = st.name, count = Util.toInt(st.count), metadata = md, pos = Util.toInt(st.pos), id = st.id, o = st.o }
      end
    end
  end
  local numbered
  self.inventory, numbered = Identity.load(self.inventory, self.citizenid)
  -- Money carried as items (cash): a balance kept in the account (an older RLX,
  -- the starting money, an offline payment) becomes banknotes in the inventory.
  self.carried = {}
  for _, name in ipairs(Registry.accountOrder) do
    local item = Player.moneyItem(name)
    if item then
      local stored = self.accounts[name] or 0
      if stored > 0 then
        local stack
        for _, st in ipairs(self.inventory) do if st.name == item and not st.metadata then stack = st; break end end
        if stack then stack.count = stack.count + stored
        else self.inventory[#self.inventory + 1] = Identity.born({ name = item, count = stored }, self.citizenid) end
        self.accounts[name] = 0
        self.moneyConverted = true
      end
    end
  end
  Inventory.fixPositions(self)
  for _, name in ipairs(Registry.accountOrder) do
    local item = Player.moneyItem(name)
    if item then
      local n = 0
      for _, st in ipairs(self.inventory) do if st.name == item then n = n + st.count end end
      self.carried[name] = n
    end
  end
  self.maxWeight = Config.Inventory.maxWeight

  self.metadata = {}
  for k, v in pairs(Config.DefaultMetadata) do self.metadata[k] = Util.deepCopy(v) end
  if type(row.metadata) == "table" then
    for k, v in pairs(row.metadata) do
      if type(k) == "string" then self.metadata[k] = v end
    end
  end

  self.skin = type(row.skin) == "table" and row.skin or {}
  self.position = type(row.position) == "table" and row.position or nil

  self.dirty = self.moneyConverted == true or numbered == true
  self.lastJson = {}
  self.loadedAt = now()
  Characters.current[self.charId] = self
  return self
end

---------------------------------------------------------------------------
-- Internal tools
---------------------------------------------------------------------------

function Player:sync(kind, value, extra)
  -- Left: their old number may belong to someone else.
  if self.detached then return end
  lsmp.emitClient(self.source, "rlx:sync", kind, value, extra)
end

-- urgent: in the journal at once, in the database within a few seconds
-- (server/store.lua). Otherwise with the regular save.
function Player:markDirty(urgent)
  self.dirty = true
  if urgent and not self.guest and self:owns() then Store.touch("char", self.charId, self) end
end

-- Is this object still the one that speaks for the character? No once it left and
-- was loaded again: writing it would bring the past back.
function Player:owns() return Characters.current[self.charId] == self end

function Player:updatePublicMeta()
  local pm = Config.PublicMeta
  if pm.job then
    local j = self:getJob()
    lsmp.setPlayerMeta(self.source, "rlx:job", { name = j.name, label = j.label, grade = j.grade, gradeLabel = j.grade_label, onDuty = j.onDuty })
  end
  if pm.gang then
    local g = self:getGang()
    lsmp.setPlayerMeta(self.source, "rlx:gang", { name = g.name, label = g.label, grade = g.grade, gradeLabel = g.grade_label })
  end
  if pm.name then lsmp.setPlayerMeta(self.source, "rlx:name", self:getName()) end
end

function Player:clearPublicMeta()
  lsmp.setPlayerMeta(self.source, "rlx:job", nil)
  lsmp.setPlayerMeta(self.source, "rlx:gang", nil)
  lsmp.setPlayerMeta(self.source, "rlx:name", nil)
end

---------------------------------------------------------------------------
-- Identity
---------------------------------------------------------------------------

function Player:getSource() return self.source end
function Player:getIdentifier() return self.citizenid end
function Player:getCitizenId() return self.citizenid end
function Player:getCharId() return self.charId end
function Player:getLsmpId() return self.lsmpId end
function Player:getLicense() return self.license end
function Player:isGuest() return self.guest end
function Player:getName() return self.firstname .. " " .. self.lastname end
function Player:getFirstName() return self.firstname end
function Player:getLastName() return self.lastname end
function Player:getDob() return self.dob end
function Player:getSex() return self.sex end
function Player:getHeight() return self.height end
function Player:getAccountName() return self.accountName end

function Player:setName(firstname, lastname)
  local f, l = Characters.cleanName(firstname), Characters.cleanName(lastname)
  if not f or not l then return false, E("char_bad_name") end
  local hooked, why = Hooks.run("setName", { source = self.source, firstname = f, lastname = l, oldFirstname = self.firstname, oldLastname = self.lastname }, { "oldFirstname", "oldLastname" })
  if not hooked then return false, why or E("refused") end
  f, l = Characters.cleanName(hooked.firstname) or f, Characters.cleanName(hooked.lastname) or l
  self.firstname, self.lastname = f, l
  self:markDirty(true)
  self:sync("name", { firstname = f, lastname = l })
  if Config.PublicMeta.name then lsmp.setPlayerMeta(self.source, "rlx:name", self:getName()) end
  lsmp.emit("rlx:nameChanged", self.source, f, l)
  return true
end

---------------------------------------------------------------------------
-- Money
---------------------------------------------------------------------------

-- The item of an account carried as items (cash), when the inventory is RLX's.
function Player.moneyItem(name)
  local def = Registry.accounts[name]
  local item = def and def.item
  if not item or not Registry.items[item] or not Modules.on("inventory") then return nil end
  return item
end

local function accountInfo(self, name)
  local def = Registry.accounts[name]
  return { name = name, label = def and def.label or name, money = self:getAccountMoney(name), item = Player.moneyItem(name) }
end

function Player:getAccounts()
  local out = {}
  for _, name in ipairs(Registry.accountOrder) do out[#out + 1] = accountInfo(self, name) end
  return out
end

function Player:getAccount(name)
  if self.accounts[name] == nil then return nil end
  return accountInfo(self, name)
end

function Player:getAccountMoney(name)
  local item = Player.moneyItem(name)
  if item then return self:getItemCount(item) end
  return self.accounts[name] or 0
end

-- Money carried as items: the change goes through the inventory; the event
-- (rlx:moneyChanged, with this reason) comes from Player:inventoryChanged.
local function changeItemMoney(self, name, item, old, new, reason)
  self.moneyReason = reason
  local ok, err
  if new > old then ok, err = self:addItem(item, new - old)
  else ok, err = self:removeItem(item, old - new) end
  self.moneyReason = nil
  if not ok then return false, err or E("not_enough_money") end
  return true
end

local function changeMoney(self, hook, name, amount, reason, compute)
  if self.accounts[name] == nil then return false, E("cmd_bad_account", name) end
  amount = Util.toInt(amount)
  if not amount or amount < 0 then return false, E("invalid_amount") end
  reason = reason and tostring(reason) or "unknown"
  local data, why = Hooks.run(hook, { source = self.source, account = name, amount = amount, reason = reason }, { "account" })
  if not data then return false, why or E("refused") end
  amount = Util.toInt(data.amount)
  if not amount or amount < 0 then return false, E("invalid_amount") end
  local old = self:getAccountMoney(name)
  local new, err = compute(old, amount)
  if not new then return false, err end
  if new == old then return true end
  local item = Player.moneyItem(name)
  if item then return changeItemMoney(self, name, item, old, new, reason) end
  self.accounts[name] = new
  self:markDirty(true)
  self:sync("account", accountInfo(self, name))
  lsmp.emit("rlx:moneyChanged", self.source, name, new, new - old, reason)
  return true
end

function Player:addAccountMoney(name, amount, reason)
  return changeMoney(self, "addMoney", name, amount, reason, function(old, a)
    if old + a > 9007199254740991 then return nil, E("invalid_amount") end
    return old + a
  end)
end

function Player:removeAccountMoney(name, amount, reason)
  return changeMoney(self, "removeMoney", name, amount, reason, function(old, a)
    local def = Registry.accounts[name]
    if old - a < 0 and not (def and def.allowNegative) then return nil, E("not_enough_money") end
    return old - a
  end)
end

function Player:setAccountMoney(name, amount, reason)
  return changeMoney(self, "setMoney", name, amount, reason, function(_, a) return a end)
end

-- Shortcuts for the "money" account (cash).
function Player:getMoney() return self:getAccountMoney("money") end
function Player:addMoney(amount, reason) return self:addAccountMoney("money", amount, reason) end
function Player:removeMoney(amount, reason) return self:removeAccountMoney("money", amount, reason) end
function Player:setMoney(amount, reason) return self:setAccountMoney("money", amount, reason) end

---------------------------------------------------------------------------
-- Job, duty, gang
---------------------------------------------------------------------------

local function groupInfo(store, name, grade, onDuty)
  local g = store[name]
  local gr = g and g.grades[grade]
  return {
    name = name,
    label = g and g.label or name,
    type = g and g.type or nil,
    grade = grade,
    grade_name = gr and gr.name or tostring(grade),
    grade_label = gr and gr.label or tostring(grade),
    grade_salary = gr and gr.salary or 0,
    isBoss = gr and gr.isBoss or false,
    onDuty = onDuty,
    hasDuty = g and g.duty or false,
  }
end

function Player:getJob()
  return groupInfo(Registry.jobs, self.job, self.jobGrade, self.onDuty)
end

function Player:getGang()
  local info = groupInfo(Registry.gangs, self.gang, self.gangGrade, nil)
  info.onDuty, info.hasDuty, info.grade_salary = nil, nil, nil
  return info
end

function Player:setJob(name, grade)
  local def = Registry.jobs[name]
  if not def then return false, E("cmd_bad_job", name) end
  grade = Util.toInt(grade) or def.gradeList[1].grade
  if not def.grades[grade] then return false, E("cmd_bad_grade", grade) end
  local data, why = Hooks.run("setJob", { source = self.source, job = name, grade = grade, oldJob = self.job, oldGrade = self.jobGrade })
  if not data then return false, why or E("refused") end
  name, grade = data.job, Util.toInt(data.grade)
  def = Registry.jobs[name]
  if not def or not grade or not def.grades[grade] then return false, E("cmd_bad_job", tostring(name)) end
  local old = self:getJob()
  self.job, self.jobGrade = name, grade
  if old.name ~= name then self.onDuty = (not def.duty) or def.defaultDuty end
  self:markDirty(true)
  local job = self:getJob()
  self:sync("job", job, old)
  self:updatePublicMeta()
  if old.name ~= job.name or old.grade ~= job.grade then
    self:showNotification(L("job_changed", job.label, job.grade_label), "info")
  end
  lsmp.emit("rlx:jobChanged", self.source, job, old)
  return true
end

function Player:isOnDuty() return self.onDuty end

function Player:setDuty(onDuty)
  onDuty = onDuty == true
  local def = Registry.jobs[self.job]
  if not def or not def.duty then return false, E("no_duty_job") end
  if self.onDuty == onDuty then return true end
  local data, why = Hooks.run("setDuty", { source = self.source, onDuty = onDuty })
  if not data then return false, why or E("refused") end
  self.onDuty = data.onDuty == true
  self:markDirty()
  local job = self:getJob()
  self:sync("job", job, job)
  self:updatePublicMeta()
  lsmp.emit("rlx:dutyChanged", self.source, self.onDuty)
  return true
end

function Player:setGang(name, grade)
  local def = Registry.gangs[name]
  if not def then return false, E("cmd_bad_gang", name) end
  grade = Util.toInt(grade) or def.gradeList[1].grade
  if not def.grades[grade] then return false, E("cmd_bad_grade", grade) end
  local data, why = Hooks.run("setGang", { source = self.source, gang = name, grade = grade, oldGang = self.gang, oldGrade = self.gangGrade })
  if not data then return false, why or E("refused") end
  name, grade = data.gang, Util.toInt(data.grade)
  def = Registry.gangs[name]
  if not def or not grade or not def.grades[grade] then return false, E("cmd_bad_gang", tostring(name)) end
  local old = self:getGang()
  self.gang, self.gangGrade = name, grade
  self:markDirty(true)
  local gang = self:getGang()
  self:sync("gang", gang, old)
  self:updatePublicMeta()
  if old.name ~= gang.name or old.grade ~= gang.grade then
    self:showNotification(L("gang_changed", gang.label, gang.grade_label), "info")
  end
  lsmp.emit("rlx:gangChanged", self.source, gang, old)
  return true
end

---------------------------------------------------------------------------
-- Metadata (hunger, thirst, licenses, anything else)
---------------------------------------------------------------------------

function Player:getMeta(key)
  if key == nil then return Util.deepCopy(self.metadata) end
  return Util.deepCopy(self.metadata[key])
end

function Player:setMeta(key, value)
  if type(key) ~= "string" or key == "" or #key > 64 then return false, "invalid key" end
  if value == lsmp.null then value = nil end
  if value ~= nil then
    local ok = pcall(lsmp.json.encode, { v = value })
    if not ok then return false, "value cannot be saved (mixed tables, functions...)" end
  end
  if Util.equals(self.metadata[key], value) then return true end
  self.metadata[key] = Util.deepCopy(value)
  self:markDirty(true)
  self:sync("meta", { key = key, value = value })
  lsmp.emit("rlx:metaChanged", self.source, key, value)
  return true
end

-- Other names for the same methods.
Player.getMetaData = Player.getMeta
Player.setMetaData = Player.setMeta

function Player:isDead() return self.metadata.isDead == true end

---------------------------------------------------------------------------
-- Appearance (handled by an appearance resource; the framework keeps it)
---------------------------------------------------------------------------

function Player:getSkin() return Util.deepCopy(self.skin) end

function Player:setSkin(skin)
  if type(skin) ~= "table" then return false, "invalid appearance" end
  local hooked, why = Hooks.run("setSkin", { source = self.source, skin = skin })
  if not hooked then return false, why or E("refused") end
  if type(hooked.skin) == "table" then skin = hooked.skin end
  local ok = pcall(lsmp.json.encode, skin)
  if not ok then return false, "appearance cannot be saved" end
  self.skin = Util.deepCopy(skin)
  self:markDirty(true)
  lsmp.emit("rlx:skinChanged", self.source)
  return true
end

---------------------------------------------------------------------------
-- Position
---------------------------------------------------------------------------

function Player:getCoords()
  local ped = lsmp.getPlayerPed(self.source)
  local c = ped and lsmp.getEntityCoords(ped)
  if c then
    return { x = c.x, y = c.y, z = c.z, heading = self.position and self.position.heading or 0.0 }
  end
  return self.position and Util.deepCopy(self.position) or nil
end

function Player:setCoords(x, y, z, heading)
  if type(x) == "table" then x, y, z, heading = x.x, x.y, x.z, x.heading or y end
  x, y, z = Util.toNumber(x), Util.toNumber(y), Util.toNumber(z)
  if not x or not y or not z then return false, "invalid position" end
  heading = Util.toNumber(heading)
  lsmp.emitClient(self.source, "rlx:teleport", x + 0.0, y + 0.0, z + 0.0, heading and heading + 0.0 or nil)
  return true
end

---------------------------------------------------------------------------
-- Misc
---------------------------------------------------------------------------

-- Time played by this character: { total = seconds, session = seconds } (server/activity.lua).
function Player:getPlaytime() return Activity.playtime(self.source) end
-- Away from keyboard (has not moved for Config.Afk.minutes).
function Player:isAfk() return Activity.isAfk(self.source) end

function Player:showNotification(text, kind, durationMs)
  lsmp.emitClient(self.source, "rlx:notify", tostring(text), kind and tostring(kind) or "info", Util.toInt(durationMs))
  return true
end
Player.notify = Player.showNotification

function Player:triggerEvent(name, ...)
  return lsmp.emitClient(self.source, name, ...)
end

function Player:kick(reason)
  return lsmp.kickPlayer(self.source, reason and tostring(reason) or nil)
end

-- The highest LS:MP permission group ("admin"...), "user" otherwise.
function Player:getGroup()
  local groups = lsmp.perms.getPlayerGroups(self.source) or {}
  for _, g in ipairs(groups) do
    if g.id ~= "default" then return g.id end
  end
  return "user"
end

function Player:hasPermission(permission)
  return lsmp.perms.has(self.source, tostring(permission))
end

---------------------------------------------------------------------------
-- What the player's client receives, and what other resources see
---------------------------------------------------------------------------

function Player:toClient()
  return {
    source = self.source,
    charId = self.charId,
    citizenid = self.citizenid,
    identifier = self.citizenid,
    firstname = self.firstname,
    lastname = self.lastname,
    dob = self.dob,
    sex = self.sex,
    height = self.height,
    accounts = self:getAccounts(),
    job = self:getJob(),
    gang = self:getGang(),
    inventory = self:getInventory(),
    weight = self:getWeight(),
    maxWeight = self.maxWeight,
    metadata = Util.deepCopy(self.metadata),
    guest = self.guest,
  }
end

-- Summary for RLX.GetPlayers() and other lists.
function Player:summary()
  return {
    source = self.source,
    charId = self.charId,
    citizenid = self.citizenid,
    name = self:getName(),
    job = self.job,
    jobGrade = self.jobGrade,
    onDuty = self.onDuty,
    gang = self.gang,
  }
end

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------

-- Encoding of a column, keeping the last valid version if the
-- new one fails (a resource put something odd in the metadata).
local function column(self, key, value)
  local ok, text = pcall(DB.encode, value)
  if ok then
    self.lastJson[key] = text
    return text
  end
  lsmp.error("[RLX] " .. self.citizenid .. ": column " .. key .. " cannot be saved: " .. tostring(text))
  return self.lastJson[key] or (key == "position" and "" or "{}")
end

-- The photograph of a character: everything of its row, at this instant.
Store.define("char", function(self)
  if not self:owns() then return nil end
  self.dirty = false
  -- Detached (left): their old number may belong to someone else.
  local c
  if self.detached then c = self.position else c = (Spectate and Spectate.savedCoords(self.source)) or self:getCoords() end
  if c then
    local function r(v, n) return math.floor(v * n + 0.5) / n end
    self.position = { x = r(c.x, 100), y = r(c.y, 100), z = r(c.z, 100), heading = r(c.heading or 0.0, 10) }
  end
  return "char_save", {
    self.firstname, self.lastname,
    column(self, "accounts", self.accounts),
    self.job, self.jobGrade, self.gang, self.gangGrade, self.onDuty and 1 or 0,
    column(self, "inventory", lsmp.json.array(self:rawInventory())),
    column(self, "metadata", self.metadata),
    column(self, "skin", self.skin),
    column(self, "position", self.position),
    now(), self.charId,
  }
end, function(self)
  lsmp.emit("rlx:playerSaved", self.source, self.charId)
end)

-- Writes this character now, with everything else that waits (what changed together
-- is saved together). Waits for the database: in a handler or an lsmp.createThread.
function Player:save()
  if self.guest then self.dirty = false; return true end
  Store.touch("char", self.charId, self)
  local ok = Store.commit()
  return ok == true
end
Player.flush = Player.save

---------------------------------------------------------------------------
-- A registry changed while players are in game (RLX.RegisterJob, a setting of
-- LS:MP...): what they already hold follows at once.
---------------------------------------------------------------------------

-- The job or gang a player holds is kept even when it no longer exists (its
-- name as label, no salary): a resource restarting must not fire anybody.
lsmp.on("rlx:registryChanged", function(kind, name)
  for _, P in pairs(Players) do
    if kind == "job" and P.job == name then
      local def = Registry.jobs[name]
      if def and not def.duty then P.onDuty = true end
      local job = P:getJob()
      P:sync("job", job, job)
      P:updatePublicMeta()
    elseif kind == "gang" and P.gang == name then
      local gang = P:getGang()
      P:sync("gang", gang, gang)
      P:updatePublicMeta()
    elseif kind == "status" and Registry.statuses[name] and Modules.on("status") then
      Status.ensure(P)
    elseif kind == "account" and Registry.accounts[name] then
      if P.accounts[name] == nil then P.accounts[name] = 0 end
      P:sync("account", P:getAccount(name))
    elseif kind == "item" and not P.itemsStale and P:getItemCount(name) > 0 then
      -- Its name and weight in the inventory (grouped: a resource registers many items at once).
      P.itemsStale = true
      setTimeout(function()
        P.itemsStale = nil
        if Players[P.source] == P then
          P:sync("inventory", { items = P:getInventory(), weight = P:getWeight(), maxWeight = P.maxWeight })
        end
      end, 100)
    end
  end
end)
