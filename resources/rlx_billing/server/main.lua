-- RLX Billing: bills (table rlx_bills in RLX's database).

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Bills are paid.",
  societies = "Companies cash their bills.",
  database = "Its table of bills.",
})

local T = RLX.Translator(Locales)

local function fmt(n)
  local s = tostring(math.tointeger(n) or n)
  return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

BillingSQL = {
  create = [[CREATE TABLE IF NOT EXISTS rlx_bills (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    target VARCHAR(16) NOT NULL,
    target_name VARCHAR(80) NOT NULL,
    sender VARCHAR(16) NOT NULL,
    sender_name VARCHAR(80) NOT NULL,
    society VARCHAR(64) NULL,
    label VARCHAR(120) NOT NULL,
    amount INT NOT NULL,
    created BIGINT NOT NULL,
    paid BIGINT NULL,
    KEY by_target (target, paid)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
  insert = "INSERT INTO rlx_bills (target, target_name, sender, sender_name, society, label, amount, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
  unpaid = "SELECT id, sender, sender_name, society, label, amount, created FROM rlx_bills WHERE target = ? AND paid IS NULL ORDER BY id",
  get = "SELECT id, target, sender, sender_name, society, label, amount FROM rlx_bills WHERE id = ? AND paid IS NULL",
  pay = "UPDATE rlx_bills SET paid = ? WHERE id = ? AND paid IS NULL",
}

local ready = false
lsmp.createThread(function()
  local ok, err = RLX.DB.query(BillingSQL.create)
  ready = ok ~= nil
  if not ready then lsmp.error("[rlx_billing] could not create the table: " .. tostring(err)) end
end)

-- Sends a bill. society: the company that cashes it (nil: the sender's bank).
local function send(sender, target, amount, label, society)
  amount = math.tointeger(tonumber(amount))
  if not amount or amount < 1 or amount > BillingConfig.maxAmount then return false, T("invalid") end
  if sender.citizenid == target.citizenid then return false, T("self") end
  label = tostring(label or ""):sub(1, 120)
  if label == "" then label = T("default_label") end
  local id, err = RLX.DB.insert(BillingSQL.insert, {
    target.citizenid, target.name, sender.citizenid, sender.name, society or lsmp.null, label, amount, lsmp.nowMs(),
  })
  if not id then return false, err end
  target.showNotification(T("received_bill", society and ((RLX.GetJob(society) or {}).label or society) or sender.name, fmt(amount), label), "warning", 8000)
  lsmp.emit("rlx_billing:sent", sender.source, target.source, amount, label, society)
  return id
end

local function pay(source, xPlayer, bill)
  local society = bill.society ~= lsmp.null and bill.society or nil
  -- Who cashes it. A company or a character that no longer exists gets
  -- nothing, and the bill can still be paid.
  local cashed = false
  if society then
    cashed = RLX.GetSocietyMoney(society) ~= nil
  else
    local sender, err = RLX.GetCharacter(bill.sender)
    if err then return xPlayer.showNotification(err, "error") end
    cashed = sender ~= nil
  end
  -- The bill, the payment and who receives it, together. A bill already marked
  -- paid cancels everything: it is never paid twice.
  local reason = "bill:" .. bill.id
  local ok, why = RLX.Transaction(function(tx)
    tx.removeAccountMoney(xPlayer.citizenid, BillingConfig.account, bill.amount, reason)
    if cashed and society then tx.addSocietyMoney(society, bill.amount, reason)
    elseif cashed then tx.addAccountMoney(bill.sender, "bank", bill.amount, reason) end
    tx.query(BillingSQL.pay, { lsmp.nowMs(), bill.id }, { min = 1 })
  end)
  if not ok then
    local poor = RLX.GetLastError() == "not_enough_money"
    -- Paid meanwhile: nothing to say.
    local unpaid, err = RLX.DB.single(BillingSQL.get, { bill.id })
    if not unpaid and not err then return end
    return xPlayer.showNotification(poor and T("no_money") or why or "?", "error")
  end
  xPlayer.showNotification(T("paid", fmt(bill.amount)), "success")
  local senderSrc = RLX.GetPlayerFromCitizenId(bill.sender)
  if senderSrc then senderSrc.showNotification(T("bill_paid", xPlayer.name, fmt(bill.amount)), "success") end
  RLX.Log("billing", T("log_paid"), ("%s [%s]: %d $ to %s (%s)"):format(xPlayer.name, xPlayer.citizenid, bill.amount, society or bill.sender_name, bill.label), "info")
  lsmp.emit("rlx_billing:paid", source, bill.id, bill.amount, society)
end

local function openBills(source)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  local rows = RLX.DB.query(BillingSQL.unpaid, { xPlayer.citizenid }) or {}
  if #rows == 0 then return xPlayer.showNotification(T("none"), "info") end
  local items, from = {}, {}
  for i, b in ipairs(rows) do
    local who = b.society ~= lsmp.null and b.society and ((RLX.GetJob(b.society) or {}).label or b.society) or b.sender_name
    from[i] = who
    items[#items + 1] = { label = b.label, rightLabel = fmt(b.amount) .. " $", value = i, description = T("from", who) }
  end
  local index = RLX.OpenMenu(source, { title = T("title"), items = items })
  local b = index and rows[index]
  if not b then return end
  if not RLX.Confirm(source, { title = T("pay_title"), text = T("pay_text", b.label, fmt(b.amount), from[index]) }) then return end
  local fresh = RLX.DB.single(BillingSQL.get, { b.id })
  if not fresh or fresh.target ~= xPlayer.citizenid then return end
  pay(source, xPlayer, fresh)
end

-- /bills: pay or refuse your bills.
for _, name in ipairs({ "bills" }) do
  RLX.RegisterCommand(name, { help = T("bills_help"), permission = false, console = false }, function(ctx) openBills(ctx.source) end)
end

-- /bill <player> <amount> [reason].
for _, cmdName in ipairs({ "bill" }) do RLX.RegisterCommand(cmdName, {
  help = T("bill_help"),
  permission = false, console = false,
  params = { { name = "player", type = "player" }, { name = "amount", type = "int" }, { name = "reason", type = "text", optional = true } },
}, function(ctx, args)
  local me, target = ctx.player, RLX.GetPlayer(args.player)
  if not me or not target then return end
  local job = me.job
  local def = job and RLX.GetJob(job.name)
  local society = nil
  if def and def.society and (job.onDuty or not job.hasDuty) then
    society = job.name
  elseif not BillingConfig.allowPersonal then
    return ctx.reply(T("cannot_bill"), "error")
  end
  local a, b = me.coords, target.coords
  if not a or not b or math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) > BillingConfig.distance then
    return ctx.reply(T("too_far"), "error")
  end
  local ok, err = send(me, target, args.amount, args.reason, society)
  if not ok then return ctx.reply(err or "?", "error") end
  ctx.reply(T("sent", target.name, fmt(args.amount)), "success")
end) end

-- Job menu (F6): "Bill" for every job with a company account.
lsmp.createThread(function()
  local jobs = {}
  for name, j in pairs(RLX.GetJobs() or {}) do if j.society then jobs[name] = 0 end end
  if not next(jobs) then return end
  RLX.RegisterJobAction({
    id = "bill", label = T("action_label"), description = T("action_desc"),
    job = jobs, target = "player", distance = BillingConfig.distance, order = 90,
  }, function(source, target)
    local me, other = RLX.GetPlayer(source), RLX.GetPlayer(target)
    if not me or not other then return end
    local a = RLX.Input(source, { title = T("action_label"), submit = T("action_label"), fields = {
      { name = "amount", label = T("field_amount"), type = "number", min = 1, max = BillingConfig.maxAmount, required = true },
      { name = "label", label = T("field_label"), type = "text", maxLength = 120 },
    } })
    if not a then return end
    me = RLX.GetPlayer(source)
    local society = me and me.job and me.job.name
    local ok, err = send(me, other, a.amount, a.label, society)
    if not ok then return me.showNotification(err or "?", "error") end
    me.showNotification(T("sent", other.name, fmt(math.tointeger(tonumber(a.amount)) or 0)), "success")
  end)
end)

-- For other resources (server): a bill from the company `society`
-- (or from nobody) to the player `targetSource`. Returns the bill's id.
lsmp.onCall("rlx_billing:send", function(caller, targetSource, amount, label, society, senderSource)
  if caller ~= nil then return nil end
  local target = RLX.GetPlayer(targetSource)
  if not target then return nil end
  local sender = senderSource and RLX.GetPlayer(senderSource) or { citizenid = "SYSTEM", name = society or T("system"), source = nil }
  return (send(sender, target, amount, label, society))
end)
