-- RLX Bank: counters and ATMs (shared/config.lua).
-- Cash = RLX "money" account, bank = RLX "bank" account. Account numbers
-- (IBAN), statements and bank cards are the RLX core's (banking and
-- transactions modules): this resource is the counters, the ATMs and their menus.

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Deposits, withdrawals, transfers and bank cards.",
})

local T = RLX.Translator(Locales)

-- How the bank's own movements read on a statement.
RLX.RegisterMoneyReason("bank:deposit", { en = "Deposit", fr = "Dépôt" })
RLX.RegisterMoneyReason("bank:withdraw", { en = "Withdrawal", fr = "Retrait" })
RLX.RegisterMoneyReason("bank:card", { en = "Bank card", fr = "Carte bancaire" })
RLX.RegisterMoneyReason("transfer-fee", { en = "Transfer fee", fr = "Frais de virement" })

local function fmt(n)
  local s = tostring(math.tointeger(n) or n)
  return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

local banking = RLX.IsModuleEnabled("banking")

local function amountInput(source, title)
  local answer = RLX.Input(source, { title = title, fields = { { name = "amount", label = T("amount"), type = "number", min = 1, max = BankConfig.maxAmount, required = true } } })
  local amount = answer and math.tointeger(tonumber(answer.amount))
  if not amount or amount < 1 or amount > BankConfig.maxAmount then return nil end
  return amount
end

-- Called right after the refusal: says why.
local function refused(xPlayer, why)
  local poor = RLX.GetLastError() == "not_enough_money"
  xPlayer.showNotification(poor and T("no_money") or why or "?", "error")
end

local function deposit(source, xPlayer)
  local amount = amountInput(source, T("deposit"))
  if not amount then return end
  local ok, why = RLX.Transaction(function(tx)
    tx.removeMoney(source, amount, "bank:deposit")
    tx.addAccountMoney(source, "bank", amount, "bank:deposit")
  end)
  if not ok then return refused(xPlayer, why) end
  xPlayer.showNotification(T("deposited", fmt(amount)), "success")
end

local function withdraw(source, xPlayer)
  local amount = amountInput(source, T("withdraw"))
  if not amount then return end
  -- No room for the cash: it stays in the bank.
  local ok, why = RLX.Transaction(function(tx)
    tx.removeAccountMoney(source, "bank", amount, "bank:withdraw")
    tx.addMoney(source, amount, "bank:withdraw")
  end)
  if not ok then return refused(xPlayer, why) end
  xPlayer.showNotification(T("withdrawn", fmt(amount)), "success")
end

-- The recipient: an account number (banking module), or a citizen ID without it.
local function recipient(xPlayer, typed)
  if banking then
    local info, why = RLX.GetIbanOwner(typed)
    if not info then return nil, why end
    return { id = info.iban, owner = info.owner, name = info.name or info.iban, iban = info.iban }
  end
  local cid = tostring(typed or ""):upper():gsub("%s", "")
  local c = RLX.GetCharacter(cid)
  if not c then return nil, T("unknown") end
  return { id = cid, owner = cid, name = c.firstname .. " " .. c.lastname }
end

local function transfer(source, xPlayer)
  local answer = RLX.Input(source, {
    title = T("transfer"),
    fields = {
      { name = "to", label = banking and T("iban_field") or T("citizenid"), type = "text", required = true, maxLength = 42 },
      { name = "amount", label = T("amount"), type = "number", min = 1, max = BankConfig.maxAmount, required = true },
      { name = "reason", label = T("reason"), type = "text", maxLength = 60 },
    },
  })
  if not answer then return end
  local amount = math.tointeger(tonumber(answer.amount))
  if not amount or amount < 1 or amount > BankConfig.maxAmount then return end
  local to, why = recipient(xPlayer, answer.to)
  if not to then return xPlayer.showNotification(why or T("unknown"), "error") end
  if to.owner == xPlayer.citizenid then return xPlayer.showNotification(T("self"), "error") end
  local fee = math.floor(amount * (BankConfig.transferFeePercent or 0) / 100)
  -- Like a real bank: the name of the beneficiary before sending.
  if banking and not RLX.Confirm(source, { title = T("transfer"), text = T("confirm_transfer", fmt(amount), to.name, to.iban) }) then return end
  local ok, res = RLX.TransferMoney(source, to.id, amount, { account = "bank", fee = fee, feeTo = BankConfig.feeSociety and ("society:" .. BankConfig.feeSociety) or nil })
  if not ok then return xPlayer.showNotification(res or T("no_money"), "error") end
  -- What was really moved (a hook of another resource can change it).
  if type(res) == "table" then amount, fee = res.amount or amount, res.fee or fee end
  xPlayer.showNotification(T("transferred", fmt(amount), to.name) .. (fee > 0 and (" " .. T("fee", fmt(fee))) or ""), "success")
  local online = not to.owner:find("^society:") and RLX.GetPlayerFromCitizenId(to.owner)
  if online then online.showNotification(T("received", fmt(amount), xPlayer.name), "success") end
  RLX.Log("bank", T("log_transfer"), ("%s [%s] -> %s [%s]: %d $ %s"):format(xPlayer.name, xPlayer.citizenid, to.name, to.owner, amount, answer.reason or ""), "info")
  lsmp.emit("rlx_bank:transfer", source, to.owner, amount, answer.reason)
end

-- The last movements of the bank account (RLX.GetTransactions).
local function statement(source)
  local list = RLX.GetTransactions(source, { account = "bank", limit = BankConfig.statementLines or 15 }) or {}
  local items = {}
  for _, t in ipairs(list) do
    local sign = t.amount >= 0 and "+" or "-"
    local when = t.time and os.date("%d/%m %H:%M", t.time // 1000) or ""
    local text = t.otherName and (t.label .. " · " .. t.otherName) or t.label
    items[#items + 1] = { label = text, rightLabel = sign .. fmt(math.abs(t.amount)) .. " $",
      description = T("statement_line", when, fmt(t.balance)) .. (t.otherIban and (" · " .. t.otherIban) or ""), disabled = true }
  end
  if #items == 0 then items[1] = { label = T("statement_empty"), disabled = true } end
  RLX.OpenMenu(source, { title = T("statement"), items = items })
end

-- A new card: the old ones stop working (lost, stolen).
local function orderCard(source, xPlayer)
  local price = BankConfig.cardPrice or 0
  if not RLX.Confirm(source, { title = T("card_order"), text = price > 0 and T("card_confirm_price", fmt(price)) or T("card_confirm") }) then return end
  if price > 0 and not xPlayer.removeAccountMoney("bank", price, "bank:card") then return xPlayer.showNotification(T("no_money"), "error") end
  local ok, why = RLX.IssueBankCard(source)
  if not ok then
    if price > 0 then xPlayer.addAccountMoney("bank", price, "bank:card") end
    return xPlayer.showNotification(why, "error")
  end
  xPlayer.showNotification(T("card_done"), "success")
end

local function open(source, isBank)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  -- An ATM reads a card: no card of yours, no ATM.
  if not isBank and banking and BankConfig.atmNeedsCard ~= false then
    local iban, why = RLX.GetBankCard(source)
    if not iban then return xPlayer.showNotification(why, "error") end
  end
  local iban = banking and RLX.GetIban(source) or nil
  while true do
    local items = {
      { label = T("balance"), rightLabel = fmt(xPlayer.getAccountMoney("bank")) .. " $", disabled = true, description = iban and T("your_iban", iban) or nil },
      { label = T("cash"), rightLabel = fmt(xPlayer.getMoney()) .. " $", disabled = true },
      { label = T("deposit"), value = "deposit" },
      { label = T("withdraw"), value = "withdraw" },
    }
    if isBank then items[#items + 1] = { label = T("transfer"), value = "transfer" } end
    if RLX.IsModuleEnabled("transactions") then items[#items + 1] = { label = T("statement"), value = "statement" } end
    if isBank and banking then items[#items + 1] = { label = T("card_order"), value = "card", description = T("card_order_help") } end
    local subtitle = iban and (xPlayer.name .. " · " .. iban) or (xPlayer.name .. " · " .. xPlayer.citizenid)
    local choice = RLX.OpenMenu(source, { title = isBank and T("bank") or T("atm"), subtitle = subtitle, items = items })
    if choice == "deposit" then deposit(source, xPlayer)
    elseif choice == "withdraw" then withdraw(source, xPlayer)
    elseif choice == "transfer" then transfer(source, xPlayer)
    elseif choice == "statement" then statement(source)
    elseif choice == "card" then orderCard(source, xPlayer)
    else return end
  end
end

for i, c in ipairs(Banks) do
  RLX.AddPoint({
    id = "bank_" .. i, coords = c, radius = 1.6, text = T("open_bank"),
    marker = { type = 29, size = { x = 0.55, y = 0.55, z = 0.55 }, color = { r = 47, g = 191, b = 113, a = 150 }, rotate = true, offsetZ = 0.2 },
  }, function(source, action) if action == "press" then open(source, true) end end)
  RLX.AddBlip({ id = "bank_" .. i, coords = c, sprite = 108, color = 2, scale = 0.75, label = T("bank") })
end

-- Every ATM of the map (scenery models): Alt targeting (rlx_target).
if BankConfig.atmModels and #BankConfig.atmModels > 0 then
  RLX.AddTarget({ id = "atm", label = T("atm"), type = "object", models = BankConfig.atmModels, distance = 2.0, order = 10 },
    function(source) open(source, false) end)
end

for i, c in ipairs(ATMs) do
  RLX.AddPoint({ id = "atm_" .. i, coords = c, radius = 1.2, text = T("open_atm") }, function(source, action)
    if action == "press" then open(source, false) end
  end)
end
