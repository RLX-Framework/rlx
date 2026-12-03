-- RLX: statements (transactions module), table rlx_transactions.
--
-- Every movement of the accounts listed in Config.Transactions.accounts
-- (bank by default) and of the company accounts is written down: who, which
-- account, how much, the balance after it, the reason, the other party.
-- Nothing to call: the money methods (xPlayer.addAccountMoney..., offline
-- money, RLX.AddSocietyMoney...) feed it. Reading: RLX.GetTransactions,
-- RLX.GetSocietyTransactions, xPlayer.getTransactions.
--
-- Reasons are free text ("bank:deposit", "shop:market"...). A statement shows
-- a readable label: the core knows its own, a resource adds its own with
-- RLX.RegisterMoneyReason("garage", { en = "Garage", fr = "Garage" })
-- ("garage" matches "garage" and "garage:<anything>").
--
-- RLX.TransferMoney moves money between two parties (a player, a citizenid
-- or "society:<name>") and writes the other party on both lines.

Transactions = { pending = {}, reasons = {} }

local function enabled() return Modules.on("transactions") end
local cfg = function() return Config.Transactions or {} end

DB.SQL.tx_insert = "INSERT INTO rlx_transactions (owner, account, amount, balance, reason, other, created) VALUES (?, ?, ?, ?, ?, ?, ?)"
DB.SQL.tx_list = "SELECT id, account, amount, balance, reason, other, created FROM rlx_transactions WHERE owner = ? AND account = ? AND id < ? ORDER BY id DESC LIMIT ?"
DB.SQL.tx_list_all = "SELECT id, account, amount, balance, reason, other, created FROM rlx_transactions WHERE owner = ? AND id < ? ORDER BY id DESC LIMIT ?"
DB.SQL.tx_prune = "DELETE FROM rlx_transactions WHERE created < ?"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_transactions (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    owner VARCHAR(80) NOT NULL,
    account VARCHAR(32) NOT NULL,
    amount BIGINT NOT NULL,
    balance BIGINT NOT NULL,
    reason VARCHAR(96) NOT NULL,
    other VARCHAR(80) NOT NULL DEFAULT '',
    created BIGINT NOT NULL,
    KEY by_owner (owner, account, id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

local MAX_ID = 9007199254740991

---------------------------------------------------------------------------
-- Readable reasons
---------------------------------------------------------------------------

-- prefix -> label ({ en, fr } or text). The longest prefix wins.
function Transactions.registerReason(prefix, label)
  if type(prefix) ~= "string" or not prefix:match("^[%w_%-%.:]+$") or #prefix > 64 then return false, "invalid reason prefix" end
  if label == nil then Transactions.reasons[prefix] = nil; return true end
  if type(label) ~= "string" and not Util.isLocalized(label) then return false, "label: text or { en, fr } expected" end
  Transactions.reasons[prefix] = label
  return true
end

for prefix, key in pairs({
  paycheck = "tx_paycheck", transfer = "tx_transfer", shop = "tx_shop", ["shop-sell"] = "tx_shop_sell",
  ["shop-refund"] = "tx_refund", property = "tx_property", ["property-sell"] = "tx_property_sell", bill = "tx_bill",
  admin = "tx_admin", fine = "tx_fine",
}) do Transactions.reasons[prefix] = { key = key } end

function Transactions.describe(reason)
  reason = tostring(reason or "")
  local best, bestLen
  for prefix, label in pairs(Transactions.reasons) do
    if (reason == prefix or reason:sub(1, #prefix + 1) == prefix .. ":") and (not bestLen or #prefix > bestLen) then
      best, bestLen = label, #prefix
    end
  end
  if not best then return reason end
  if type(best) == "table" and best.key then return L(best.key) end
  return Util.tr(best) or reason
end

---------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------

local function recorded(account)
  for _, a in ipairs(cfg().accounts or {}) do if a == account then return true end end
  return false
end

-- The other party of a movement, read from its reason ("transfer:<id>").
local function otherOf(reason)
  local who = tostring(reason or ""):match("^transfer:(.+)$")
  return who and who:sub(1, 80) or ""
end

function Transactions.add(owner, account, delta, balance, reason)
  if not enabled() or delta == 0 then return end
  Transactions.pending[#Transactions.pending + 1] = {
    owner = tostring(owner):sub(1, 80), account = tostring(account):sub(1, 32), amount = math.tointeger(delta) or 0,
    balance = math.tointeger(balance) or 0, reason = tostring(reason or "unknown"):sub(1, 96), other = otherOf(reason),
    created = lsmp.nowMs(),
  }
end

-- Writes what is waiting (waits for the database).
function Transactions.flush()
  if Transactions.flushing or #Transactions.pending == 0 or not DB.ready then return end
  Transactions.flushing = true
  local list = Transactions.pending
  Transactions.pending = {}
  for i, t in ipairs(list) do
    local res = DB.run("tx_insert", { t.owner, t.account, t.amount, t.balance, t.reason, t.other, t.created })
    if not res then
      -- Kept for the next try, in order.
      for j = #list, i, -1 do table.insert(Transactions.pending, 1, list[j]) end
      break
    end
  end
  Transactions.flushing = false
end

lsmp.on("rlx:moneyChanged", function(src, account, balance, delta, reason)
  local P = Players[src]
  if P and recorded(account) then Transactions.add(P.citizenid, account, delta, balance, reason) end
end)
lsmp.on("rlx:offlineMoneyChanged", function(citizenid, account, balance, delta, reason)
  if recorded(account) then Transactions.add(citizenid, account, delta, balance, reason) end
end)
lsmp.on("rlx:societyMoneyChanged", function(name, balance, delta, reason)
  if cfg().societies ~= false then Transactions.add("society:" .. tostring(name), "society", delta, balance, reason) end
end)

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------

-- Names of the other parties, in one go per statement.
local function nameOf(other, cache)
  if other == "" then return nil end
  if cache[other] ~= nil then return cache[other] or nil end
  local soc = other:match("^society:(.+)$")
  local name
  if soc then
    local s = Societies.list[soc]
    name = s and s.label or soc
  else
    local P = PlayerByCitizen[other] and Players[PlayerByCitizen[other]]
    if P then name = P:getName()
    else
      local rows = DB.run("char_by_citizenid", { other })
      local r = rows and rows[1]
      name = r and (r.firstname .. " " .. r.lastname) or nil
    end
  end
  cache[other] = name or false
  return name
end

-- opts = { account, limit (1..100, default 20), before (an id: the page after it) }.
local function list(owner, opts)
  if not DB.waitReady(15000) then return nil, E("db_unavailable") end
  Transactions.flush()
  opts = type(opts) == "table" and opts or {}
  local limit = Util.clamp(Util.toInt(opts.limit) or 20, 1, 100)
  local before = Util.toInt(opts.before) or MAX_ID
  local rows, err
  if opts.account then rows, err = DB.run("tx_list", { owner, tostring(opts.account), before, limit })
  else rows, err = DB.run("tx_list_all", { owner, before, limit }) end
  if not rows then return nil, err end
  local out, cache = {}, {}
  for _, r in ipairs(rows) do
    local other = r.other ~= lsmp.null and tostring(r.other or "") or ""
    out[#out + 1] = {
      id = Util.toInt(r.id), account = r.account, amount = Util.toInt(r.amount) or 0, balance = Util.toInt(r.balance) or 0,
      reason = r.reason, label = Transactions.describe(r.reason), other = other ~= "" and other or nil,
      otherName = nameOf(other, cache), time = Util.toInt(r.created),
      otherIban = other ~= "" and Banking and Banking.byOwner[other] and Banking.format(Banking.byOwner[other].iban) or nil,
    }
  end
  return out
end

-- who: a player (source) or a citizenid.
function Transactions.forCharacter(who, opts)
  local cid = who
  if math.type(who) == "integer" or tonumber(who) then
    local P = Players[Util.toInt(who) or -1]
    if not P then return nil, E("cmd_not_loaded") end
    cid = P.citizenid
  end
  if type(cid) ~= "string" or cid == "" then return nil, "citizenid expected" end
  opts = type(opts) == "table" and opts or {}
  if opts.account == nil then opts = Util.deepCopy(opts); opts.account = "bank" end
  return list(cid, opts)
end

function Transactions.forSociety(name, opts)
  if type(name) ~= "string" or not Societies.list[name] then return nil, "unknown company: " .. tostring(name) end
  return list("society:" .. name, opts)
end

function Player:getTransactions(account, limit)
  return Transactions.forCharacter(self.source, { account = account or "bank", limit = limit })
end

---------------------------------------------------------------------------
-- Transfers
---------------------------------------------------------------------------

-- A party: { kind = "player", P } | { kind = "offline", cid } | { kind = "society", name }.
local function party(v)
  if math.type(v) == "integer" or (type(v) == "number") then
    local P = Players[Util.toInt(v) or -1]
    if not P then return nil, E("cmd_not_loaded") end
    return { kind = "player", P = P, id = P.citizenid }
  end
  if type(v) ~= "string" or v == "" then return nil, "player, citizenid, IBAN or society:<name> expected" end
  -- An account number (banking module): its owner.
  if Banking and Modules.on("banking") and v:upper():gsub("%s", ""):match("^%u%u%d%d%d%d%d%d%d%d") then
    local info, why = Banking.ownerInfo(v)
    if not info then return nil, why end
    v = info.owner
  end
  local soc = v:match("^society:(.+)$")
  if soc then
    if not Societies.list[soc] then return nil, "unknown company: " .. soc end
    return { kind = "society", name = soc, id = v }
  end
  local src = PlayerByCitizen[v]
  if src and Players[src] then return { kind = "player", P = Players[src], id = v } end
  return { kind = "offline", cid = v, id = v }
end

local function take(p, account, amount, reason)
  if p.kind == "player" then return p.P:removeAccountMoney(account, amount, reason) end
  if p.kind == "society" then return Societies.removeMoney(p.name, amount, reason) end
  return Offline.addAccountMoney(p.cid, account, -amount, reason)
end

local function give(p, account, amount, reason)
  if p.kind == "player" then return p.P:addAccountMoney(account, amount, reason) end
  if p.kind == "society" then return Societies.addMoney(p.name, amount, reason) end
  return Offline.addAccountMoney(p.cid, account, amount, reason)
end

-- RLX.TransferMoney(from, to, amount, { account = "bank", toAccount, fee = 0, feeTo = "society:...", reason = "transfer" })
-- from / to: a player (source), a citizenid or "society:<name>". The fee is paid
-- by the sender on top of the amount. -> true and { amount, fee } (what was
-- really moved: a hook can change both), or false and the reason.
function Transactions.transfer(from, to, amount, opts)
  opts = type(opts) == "table" and opts or {}
  amount = Util.toInt(amount)
  if not amount or amount < 1 then return false, E("invalid_amount") end
  local fee = math.max(0, Util.toInt(opts.fee) or 0)
  local account = type(opts.account) == "string" and opts.account or "bank"
  local toAccount = type(opts.toAccount) == "string" and opts.toAccount or account
  local a, errA = party(from)
  if not a then return false, errA end
  local b, errB = party(to)
  if not b then return false, errB end
  -- A company has one account: `account` / `toAccount` are for characters.
  if a.kind ~= "society" and not Registry.accounts[account] then return false, "unknown account: " .. account end
  if b.kind ~= "society" and not Registry.accounts[toAccount] then return false, "unknown account: " .. toAccount end
  if a.id == b.id then return false, E("transfer_self") end
  if b.kind == "offline" and not Offline.getCharacter(b.cid) then return false, E("char_not_found") end
  local base = type(opts.reason) == "string" and opts.reason:match("^[%w_%-%.]+$") and opts.reason or "transfer"
  local hooked, whyHook = Hooks.run("transferMoney", {
    source = a.kind == "player" and a.P.source or nil, from = a.id, to = b.id,
    amount = amount, fee = fee, account = account, toAccount = toAccount, reason = base,
  }, { "from", "to", "account", "toAccount" })
  if not hooked then return false, whyHook or E("refused") end
  amount = Util.toInt(hooked.amount) or amount
  if amount < 1 then return false, E("invalid_amount") end
  fee = math.max(0, Util.toInt(hooked.fee) or fee)
  if type(hooked.reason) == "string" and hooked.reason:match("^[%w_%-%.]+$") then base = hooked.reason end
  local ok, why = take(a, account, amount + fee, base == "transfer" and ("transfer:" .. b.id) or base)
  if not ok then return false, why or E("not_enough_money") end
  local okB, whyB = give(b, toAccount, amount, base == "transfer" and ("transfer:" .. a.id) or base)
  if not okB then
    give(a, account, amount + fee, "transfer-refund")
    return false, whyB or E("refused")
  end
  if fee > 0 and type(opts.feeTo) == "string" then
    local f = party(opts.feeTo)
    if f then give(f, toAccount, fee, "transfer-fee") end
  end
  lsmp.emit("rlx:moneyTransferred", a.id, b.id, amount, account, fee)
  return true, { amount = amount, fee = fee }
end

---------------------------------------------------------------------------

function Transactions.init()
  if not enabled() then return end
  local days = Util.toInt(cfg().keepDays) or 90
  if days > 0 then DB.run("tx_prune", { lsmp.nowMs() - days * 86400000 }) end
  setInterval(function()
    if #Transactions.pending > 0 then lsmp.createThread(Transactions.flush) end
  end, 3000)
end
