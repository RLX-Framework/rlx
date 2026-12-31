-- RLX: account numbers and bank cards (banking module), table rlx_bank_accounts.
--
-- Every character and every company has an account number, an IBAN checked
-- like a real one (two check digits: a typo is caught): "SA42 1234 5678 9012 3456".
-- RLX.TransferMoney accepts it as a party, so a transfer goes to a number,
-- not to a name.
--
-- A bank card is an item (bank_card) of its holder's account. Only its holder
-- uses it, and ordering a new card cancels the old ones (a lost or stolen card).
--   RLX.GetIban(source | citizenid | "society:<name>")  -> "SA42 1234 5678 9012 3456"
--   RLX.GetIbanOwner(iban)   -> { owner, kind = "character" | "society", name }
--   RLX.IssueBankCard(source) / RLX.GetBankCard(source) -> the account of the valid card they hold

Banking = { byIban = {}, byOwner = {}, loaded = false }

local function enabled() return Modules.on("banking") end
local cfg = function() return Config.Banking or {} end

DB.SQL.bank_all = "SELECT iban, owner, card FROM rlx_bank_accounts"
DB.SQL.bank_insert = "INSERT INTO rlx_bank_accounts (iban, owner, card, created) VALUES (?, ?, 0, ?)"
DB.SQL.bank_set_card = "UPDATE rlx_bank_accounts SET card = ? WHERE owner = ?"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_bank_accounts (
    iban VARCHAR(34) NOT NULL PRIMARY KEY,
    owner VARCHAR(80) NOT NULL,
    card INT NOT NULL DEFAULT 0,
    created BIGINT NOT NULL,
    UNIQUE KEY by_owner (owner)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

---------------------------------------------------------------------------
-- Numbers
---------------------------------------------------------------------------

local function country()
  local c = tostring(cfg().country or "SA"):upper()
  return c:match("^%u%u$") and c or "SA"
end

-- The remainder of a long number by 97, digit by digit (ISO 7064).
local function mod97(digits)
  local r = 0
  for i = 1, #digits do r = (r * 10 + (digits:byte(i) - 48)) % 97 end
  return r
end

local function letters(s)
  return (s:gsub("%u", function(c) return tostring(c:byte() - 55) end))
end

local function checkDigits(cc, body)
  return ("%02d"):format(98 - mod97(body .. letters(cc) .. "00"))
end

-- "sa42 1234..." -> "SA4212345678901234 56" without spaces, or nil when it is not a valid number.
function Banking.normalize(s)
  if type(s) ~= "string" then return nil end
  local t = s:upper():gsub("[%s%-]", "")
  local cc, check, body = t:match("^(%u%u)(%d%d)(%d+)$")
  if not cc or #body < 8 or #body > 30 then return nil end
  if mod97(body .. letters(cc) .. check) ~= 1 then return nil end
  return t
end

function Banking.format(iban)
  if type(iban) ~= "string" then return nil end
  return (iban:gsub("(....)", "%1 "):gsub("%s+$", ""))
end

local function generate()
  local cc = country()
  -- 16 digits: the bank code (Config.Banking.bankCode), then random ones.
  local code = tostring(cfg().bankCode or "0001"):gsub("%D", ""):sub(1, 8)
  for _ = 1, 50 do
    local body = code
    while #body < 16 do body = body .. tostring(math.random(0, 9)) end
    local iban = cc .. checkDigits(cc, body) .. body
    if not Banking.byIban[iban] then return iban end
  end
  return nil
end

---------------------------------------------------------------------------
-- Accounts
---------------------------------------------------------------------------

function Banking.load()
  local rows = DB.run("bank_all", {})
  for _, r in ipairs(rows or {}) do
    local a = { iban = r.iban, owner = r.owner, card = Util.toInt(r.card) or 0 }
    Banking.byIban[a.iban] = a
    Banking.byOwner[a.owner] = a
  end
  Banking.loaded = true
end

local function waitLoaded()
  local waited = 0
  while not Banking.loaded and waited < 15000 do lsmp.wait(100); waited = waited + 100 end
  return Banking.loaded
end

-- owner: a citizenid or "society:<name>". Creates the account number the first time (waits for the database).
function Banking.ensure(owner)
  if type(owner) ~= "string" or owner == "" then return nil, "owner expected" end
  local a = Banking.byOwner[owner]
  if a then return a end
  if not DB.waitReady(15000) or not waitLoaded() then return nil, E("db_unavailable") end
  a = Banking.byOwner[owner]
  if a then return a end
  local iban = generate()
  if not iban then return nil, "no free account number" end
  local res, err = DB.run("bank_insert", { iban, owner, lsmp.nowMs() })
  if not res then
    -- Created meanwhile by another thread or server: read them again.
    Banking.load()
    if Banking.byOwner[owner] then return Banking.byOwner[owner] end
    return nil, err
  end
  a = { iban = iban, owner = owner, card = 0 }
  Banking.byIban[iban] = a
  Banking.byOwner[owner] = a
  return a
end

local function ownerOf(who)
  if math.type(who) == "integer" or (type(who) == "number") then
    local P = Players[Util.toInt(who) or -1]
    return P and P.citizenid or nil
  end
  return type(who) == "string" and who or nil
end

function Banking.ibanOf(who)
  local owner = ownerOf(who)
  if not owner then return nil, E("cmd_not_loaded") end
  local soc = owner:match("^society:(.+)$")
  if soc and not Societies.list[soc] then return nil, "unknown company: " .. soc end
  local a, err = Banking.ensure(owner)
  if not a then return nil, err end
  return Banking.format(a.iban)
end

-- { owner, kind, name } of an account number, or nil (unknown or mistyped).
function Banking.ownerInfo(iban)
  local n = Banking.normalize(iban)
  if not n then return nil, E("iban_invalid") end
  local a = Banking.byIban[n]
  if not a then return nil, E("iban_unknown") end
  local soc = a.owner:match("^society:(.+)$")
  if soc then
    local s = Societies.list[soc]
    return { owner = a.owner, kind = "society", name = s and s.label or soc, iban = Banking.format(n) }
  end
  local src = PlayerByCitizen[a.owner]
  local name
  if src and Players[src] then name = Players[src]:getName()
  else
    local c = Offline.getCharacter(a.owner)
    name = c and (c.firstname .. " " .. c.lastname) or nil
  end
  return { owner = a.owner, kind = "character", name = name, iban = Banking.format(n) }
end

---------------------------------------------------------------------------
-- Cards
---------------------------------------------------------------------------

local CARD = "bank_card"

local function last4(iban) return iban:sub(-4) end

-- A new card for the player's own account; the older ones stop working.
function Banking.issueCard(src)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  if not Registry.items[CARD] then return false, "item bank_card missing" end
  local a, err = Banking.ensure(P.citizenid)
  if not a then return false, err end
  local hooked, whyHook = Hooks.run("issueBankCard", { source = P.source, iban = Banking.format(a.iban) }, { "iban" })
  if not hooked then return false, whyHook or E("refused") end
  local v = a.card + 1
  local md = {
    iban = a.iban, holder = P.citizenid, v = v,
    label = L("card_label", last4(a.iban)),
    description = L("card_description", P:getName(), Banking.format(a.iban)),
  }
  local ok, why = Transact.run({ { "addItem", P.source, CARD, 1, md }, { "query", DB.SQL.bank_set_card, { v, P.citizenid }, { min = 1 } } })
  if not ok then return false, why end
  a.card = v
  lsmp.emit("rlx:bankCardIssued", P.source, Banking.format(a.iban))
  return true
end

-- The account of the valid card the player holds -> iban; or nil and why.
function Banking.cardOf(src)
  local P = Players[Util.toInt(src) or -1]
  if not P then return nil, E("cmd_not_loaded") end
  local a = Banking.byOwner[P.citizenid]
  local why = L("card_none")
  for _, st in ipairs(P:rawInventory()) do
    local md = st.name == CARD and st.metadata
    if type(md) == "table" then
      if md.holder ~= P.citizenid then why = L("card_not_yours")
      elseif not a or md.v ~= a.card then why = L("card_cancelled")
      else return Banking.format(a.iban) end
    end
  end
  return nil, why
end

-- A new character gets their first card (Config.Banking.starterCard).
lsmp.on("rlx:playerLoaded", function(src)
  if not enabled() then return end
  lsmp.createThread(function()
    local P = Players[src]
    if not P or P.guest then return end
    Banking.ensure(P.citizenid)
    if cfg().starterCard ~= false and not (P.metadata and P.metadata.bankCard) then
      if Banking.issueCard(src) then P:setMeta("bankCard", true) end
    end
  end)
end)

function Banking.init()
  if not enabled() then return end
  Banking.load()
  for name in pairs(Societies.list) do Banking.ensure("society:" .. name) end
end

lsmp.on("rlx:societyRegistered", function(name)
  if enabled() and Banking.loaded then lsmp.createThread(function() Banking.ensure("society:" .. name) end) end
end)

function Player:getIban() return Banking.ibanOf(self.source) end
