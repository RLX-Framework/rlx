-- RLX Society: boss menu (company account, employees, hiring).
-- Everything goes through RLX's API: company accounts, offline employees,
-- jobs. Each action checks again that the player is the boss.

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "The boss deposits and withdraws.",
  characters = "Hires, promotes and dismisses.",
  stashes = "Opens the storage of the company.",
})

local T = RLX.Translator(Locales)

local function fmt(n)
  local s = tostring(math.tointeger(n) or n)
  return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

-- The player, their job, and the job definition, if they are the boss.
local function boss(source)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return nil end
  local job = xPlayer.job
  if not job or not job.isBoss then return nil end
  local def = RLX.GetJob(job.name)
  if not def or not def.society then return nil end
  return xPlayer, job, def
end

local function gradeOf(def, n)
  for _, g in ipairs(def.grades) do if g.grade == n then return g end end
end

local function amount(source, title)
  local a = RLX.Input(source, { title = title, fields = { { name = "amount", label = T("amount"), type = "number", min = 1, required = true } } })
  local n = a and math.tointeger(tonumber(a.amount))
  if not n or n < 1 then return nil end
  return n
end

local function money(source, xPlayer, job, deposit)
  local n = amount(source, deposit and T("deposit") or T("withdraw"))
  if not n then return end
  -- A transfer between the boss's cash and the company: both statements name the other.
  local soc = "society:" .. job.name
  if deposit then
    if not RLX.TransferMoney(source, soc, n, { account = "money" }) then return xPlayer.showNotification(T("no_money"), "error") end
    xPlayer.showNotification(T("deposited", fmt(n)), "success")
  else
    if not RLX.TransferMoney(soc, source, n, { toAccount = "money" }) then return xPlayer.showNotification(T("no_money"), "error") end
    xPlayer.showNotification(T("withdrawn", fmt(n)), "success")
  end
  RLX.Log("society", deposit and T("log_deposit") or T("log_withdraw"), ("%s [%s] %s %d $ (%s)"):format(xPlayer.name, xPlayer.citizenid, deposit and "→" or "←", n, job.name), "info")
end

local function manage(source, xPlayer, job, def, e)
  local maxGrade = job.grade -- a boss does not promote anyone to their level or above
  local items = {}
  local up = gradeOf(def, e.grade + 1)
  local down = gradeOf(def, e.grade - 1)
  items[#items + 1] = { label = T("promote"), value = "up", rightLabel = up and up.label or "", disabled = not up or up.grade >= maxGrade }
  items[#items + 1] = { label = T("demote"), value = "down", rightLabel = down and down.label or "", disabled = not down }
  items[#items + 1] = { label = T("fire"), value = "fire" }
  local choice = RLX.OpenMenu(source, { title = e.name, subtitle = (gradeOf(def, e.grade) or {}).label, items = items })
  if not choice then return end
  -- Check again: still the boss, and the employee is still there, below them.
  local again = boss(source)
  if not again or e.citizenid == xPlayer.citizenid or e.grade >= maxGrade then return xPlayer.showNotification(T("cannot"), "error") end
  if choice == "up" and up and up.grade < maxGrade then
    RLX.SetJobOffline(e.citizenid, job.name, up.grade)
    xPlayer.showNotification(T("promoted", e.name, up.label), "success")
  elseif choice == "down" and down then
    RLX.SetJobOffline(e.citizenid, job.name, down.grade)
    xPlayer.showNotification(T("promoted", e.name, down.label), "success")
  elseif choice == "fire" then
    local cfg = RLX.GetConfig("DefaultJob") or { name = "unemployed", grade = 0 }
    RLX.SetJobOffline(e.citizenid, cfg.name, cfg.grade)
    xPlayer.showNotification(T("fired", e.name), "success")
  end
  RLX.Log("society", T("log_employee", choice), ("%s → %s (%s)"):format(xPlayer.name, e.name, job.name), "info")
end

local function employees(source, xPlayer, job, def)
  local list = RLX.GetEmployees(job.name) or {}
  local items = {}
  for i, e in ipairs(list) do
    local g = gradeOf(def, e.grade)
    items[#items + 1] = {
      label = e.name, rightLabel = g and g.label or tostring(e.grade), value = i,
      description = e.online and T("online") or T("offline"),
      disabled = e.citizenid == xPlayer.citizenid,
    }
  end
  local index = RLX.OpenMenu(source, { title = T("employees"), subtitle = job.label, items = items })
  local e = index and list[index]
  if e then manage(source, xPlayer, job, def, e) end
end

local function hire(source, xPlayer, job, def)
  local coords = xPlayer.coords
  local target = coords and RLX.GetClosestPlayer(coords, SocietyConfig.hireDistance, source)
  if not target then return xPlayer.showNotification(T("nobody"), "error") end
  local tPlayer = RLX.GetPlayer(target)
  if not tPlayer then return xPlayer.showNotification(T("nobody"), "error") end
  if tPlayer.job.name == job.name then return xPlayer.showNotification(T("already"), "error") end
  local first = def.grades[1]
  local yes = RLX.Confirm(target, { title = T("offer_title"), text = T("offer_text", xPlayer.name, job.label, first.label) })
  if not yes then return xPlayer.showNotification(T("refused"), "error") end
  if not boss(source) then return end
  tPlayer.setJob(job.name, first.grade)
  xPlayer.showNotification(T("hired", tPlayer.name), "success")
  tPlayer.showNotification(T("welcome", job.label), "success")
  RLX.Log("society", T("log_hire"), ("%s → %s (%s)"):format(xPlayer.name, tPlayer.name, job.name), "info")
end

-- A transfer from the company account to an account number (a supplier, a bonus).
local function companyTransfer(source, xPlayer, job)
  local a = RLX.Input(source, { title = T("transfer"), fields = {
    { name = "to", label = T("iban_field"), type = "text", required = true, maxLength = 42 },
    { name = "amount", label = T("amount"), type = "number", min = 1, required = true },
  } })
  local n = a and math.tointeger(tonumber(a.amount))
  if not n or n < 1 then return end
  local info, why = RLX.GetIbanOwner(a.to)
  if not info then return xPlayer.showNotification(why, "error") end
  if info.owner == "society:" .. job.name then return xPlayer.showNotification(T("cannot"), "error") end
  if not RLX.Confirm(source, { title = T("transfer"), text = T("confirm_transfer", fmt(n), info.name or info.iban, info.iban) }) then return end
  if not boss(source) then return end
  local ok, err = RLX.TransferMoney("society:" .. job.name, info.iban, n, { toAccount = "bank" })
  if not ok then return xPlayer.showNotification(err or T("no_money"), "error") end
  xPlayer.showNotification(T("transferred", fmt(n), info.name or info.iban), "success")
  RLX.Log("society", T("transfer"), ("%s [%s] (%s) -> %s: %d $"):format(xPlayer.name, xPlayer.citizenid, job.name, info.iban, n), "info")
end

-- The last movements of the company account (RLX.GetSocietyTransactions).
local function statement(source, job)
  local list = RLX.GetSocietyTransactions(job.name, { limit = SocietyConfig.statementLines or 20 }) or {}
  local items = {}
  for _, t in ipairs(list) do
    local when = t.time and os.date("%d/%m %H:%M", t.time // 1000) or ""
    items[#items + 1] = { label = t.otherName and (t.label .. " · " .. t.otherName) or t.label,
      rightLabel = (t.amount >= 0 and "+" or "-") .. fmt(math.abs(t.amount)) .. " $",
      description = T("statement_line", when, fmt(t.balance)), disabled = true }
  end
  if #items == 0 then items[1] = { label = T("statement_empty"), disabled = true } end
  RLX.OpenMenu(source, { title = T("statement"), subtitle = job.label, items = items })
end

local openStash

local function open(source)
  local xPlayer, job, def = boss(source)
  if not xPlayer then
    local p = RLX.GetPlayer(source)
    if p then p.showNotification(T("not_boss"), "error") end
    return
  end
  while true do
    local iban = RLX.IsModuleEnabled("banking") and RLX.GetIban("society:" .. job.name) or nil
    local items = {
      { label = T("balance"), rightLabel = fmt(RLX.GetSocietyMoney(job.name) or 0) .. " $", disabled = true, description = iban and T("company_iban", iban) or nil },
      { label = T("deposit"), value = "deposit" },
      { label = T("withdraw"), value = "withdraw" },
      { label = T("employees"), value = "employees" },
      { label = T("hire"), value = "hire" },
    }
    if iban then items[#items + 1] = { label = T("transfer"), value = "transfer" } end
    if RLX.IsModuleEnabled("transactions") then items[#items + 1] = { label = T("statement"), value = "statement" } end
    if RLX.IsModuleEnabled("stashes") then items[#items + 1] = { label = T("stash"), value = "stash" } end
    local choice = RLX.OpenMenu(source, { title = T("title"), subtitle = iban and (job.label .. " · " .. iban) or job.label, items = items })
    if not choice then return end
    xPlayer, job, def = boss(source)
    if not xPlayer then return end
    if choice == "deposit" or choice == "withdraw" then money(source, xPlayer, job, choice == "deposit")
    elseif choice == "statement" then statement(source, job)
    elseif choice == "transfer" then companyTransfer(source, xPlayer, job)
    elseif choice == "employees" then employees(source, xPlayer, job, def)
    elseif choice == "hire" then hire(source, xPlayer, job, def)
    elseif choice == "stash" then return openStash(source, job.name) end
  end
end

-- The company stash opens in the inventory window. RLX checks access.
openStash = function(source, jobName)
  local ok, why = RLX.OpenStash(source, "society:" .. jobName)
  if not ok then
    local p = RLX.GetPlayer(source)
    if p then p.showNotification(why or "?", "error") end
  end
end

if RLX.IsModuleEnabled("stashes") then
  for jobName, c in pairs(StashPoints) do
    RLX.AddPoint({
      id = "stash_" .. jobName, coords = c, radius = 1.5, text = T("open_stash"), job = jobName,
      marker = { type = 2, size = { x = 0.4, y = 0.4, z = 0.4 }, color = { r = 61, g = 139, b = 255, a = 170 }, rotate = true, offsetZ = 0.0 },
    }, function(source, action) if action == "press" then openStash(source, jobName) end end)
  end
end

for jobName, c in pairs(BossPoints) do
  RLX.AddPoint({
    id = "boss_" .. jobName, coords = c, radius = 1.5, text = T("open"), job = jobName,
    marker = { type = 2, size = { x = 0.4, y = 0.4, z = 0.4 }, color = { r = 255, g = 176, b = 32, a = 170 }, rotate = true, offsetZ = 0.0 },
  }, function(source, action) if action == "press" then open(source) end end)
end

if SocietyConfig.command then
  for _, name in ipairs({ "company" }) do RLX.RegisterCommand(name, { help = T("company_help"), permission = false, console = false }, function(ctx)
    open(ctx.source)
  end) end
end
