-- RLX: company accounts (societies module), table rlx_societies.
--
-- One account per job marked society = true (shared/jobs.lua), per gang if
-- Config.Societies.gangs, and those a resource creates (RLX.RegisterSociety).
-- The balance is in memory (immediate) and saved with everything that changed at the
-- same time (server/store.lua).

Societies = { list = {} }

local function enabled() return Modules.on("societies") end

DB.SQL.soc_all = "SELECT name, label, money FROM rlx_societies"
DB.SQL.soc_insert = "INSERT IGNORE INTO rlx_societies (name, label, money, data) VALUES (?, ?, ?, '{}')"
DB.SQL.soc_set_money = "UPDATE rlx_societies SET money = ? WHERE name = ?"
DB.SQL.soc_set_label = "UPDATE rlx_societies SET label = ? WHERE name = ?"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_societies (
    name VARCHAR(64) NOT NULL PRIMARY KEY,
    label VARCHAR(64) NOT NULL,
    money BIGINT NOT NULL DEFAULT 0,
    data TEXT NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

-- Creates the account if it does not exist (waits for the database).
function Societies.register(name, label, startMoney)
  if not enabled() then return false, "societies module disabled" end
  if not Util.isName(name) then return false, "invalid name" end
  label = tostring(label or name)
  local s = Societies.list[name]
  if s then
    if s.label ~= label then s.label = label; DB.run("soc_set_label", { label, name }) end
    return true
  end
  local money = math.max(0, Util.toInt(startMoney) or 0)
  local res, err = DB.run("soc_insert", { name, label, money })
  if not res then return false, err end
  if res.affectedRows == 0 then
    -- Already in the database (created by another version): read everything again.
    Societies.load()
  else
    Societies.list[name] = { name = name, label = label, money = money }
  end
  lsmp.emit("rlx:societyRegistered", name)
  return true
end

function Societies.load()
  local rows = DB.run("soc_all", {})
  for _, r in ipairs(rows or {}) do
    -- The one in memory is right: the database is a few seconds behind.
    if not Societies.list[r.name] then Societies.list[r.name] = { name = r.name, label = r.label, money = Util.toInt(r.money) or 0 } end
  end
end

-- The accounts of the config's jobs and gangs.
function Societies.sync()
  if not enabled() then return end
  for name, job in pairs(Registry.jobs) do
    if job.society and not Societies.list[name] then Societies.register(name, job.label) end
  end
  if Config.Societies.gangs then
    for name, gang in pairs(Registry.gangs) do
      if name ~= Config.DefaultGang.name and not Societies.list[name] then Societies.register(name, gang.label) end
    end
  end
end

function Societies.get(name)
  local s = Societies.list[name]
  return s and { name = s.name, label = s.label, money = s.money } or nil
end

function Societies.all()
  local out = {}
  for _, s in pairs(Societies.list) do out[#out + 1] = { name = s.name, label = s.label, money = s.money } end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

function Societies.getMoney(name)
  local s = Societies.list[name]
  return s and s.money or nil
end

local function change(hook, name, amount, reason, compute)
  local s = Societies.list[name]
  if not s then return false, "unknown company: " .. tostring(name) end
  amount = Util.toInt(amount)
  if not amount or amount < 0 then return false, E("invalid_amount") end
  local data, why = Hooks.run(hook, { society = name, amount = amount, reason = reason or "unknown" }, { "society" })
  if not data then return false, why or E("refused") end
  amount = Util.toInt(data.amount)
  if not amount or amount < 0 then return false, E("invalid_amount") end
  local new, err = compute(s.money, amount)
  if not new then return false, err end
  local old = s.money
  s.money = new
  Store.touch("society", name, name)
  lsmp.emit("rlx:societyMoneyChanged", name, new, new - old, reason or "unknown")
  return true
end

-- Puts back a change that was cancelled: no hook, no refusal.
function Societies.shift(name, delta, reason)
  local s = Societies.list[name]
  if not s or delta == 0 then return end
  s.money = s.money + delta
  Store.touch("society", name, name)
  lsmp.emit("rlx:societyMoneyChanged", name, s.money, delta, reason)
end

function Societies.addMoney(name, amount, reason)
  return change("addSocietyMoney", name, amount, reason, function(old, a) return old + a end)
end

function Societies.removeMoney(name, amount, reason)
  return change("removeSocietyMoney", name, amount, reason, function(old, a)
    if old < a then return nil, E("not_enough_money") end
    return old - a
  end)
end

function Societies.setMoney(name, amount, reason)
  return change("setSocietyMoney", name, amount, reason, function(_, a) return a end)
end

Store.define("society", function(name)
  local s = Societies.list[name]
  if s then return "soc_set_money", { s.money, name } end
end)

function Societies.init()
  if not enabled() then return end
  Societies.load()
  Societies.sync()
end

-- A job added while running with society = true gets its account.
lsmp.on("rlx:registryChanged", function(kind)
  if (kind == "job" or kind == "gang") and DB.ready and enabled() then Societies.sync() end
end)
