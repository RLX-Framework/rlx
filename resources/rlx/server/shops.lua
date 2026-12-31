-- RLX: shops (shops module). A shop is a list of items with their prices,
-- defined once on the server: what the player sees and pays always comes
-- from here, never from their game.
--
--   RLX.RegisterShop("market", {
--     label = "24/7",
--     mode = "buy",                       -- "buy": players buy; "sell": the shop buys from players
--     items = { { name = "bread", price = 5 }, { name = "water", price = 3, stock = 50 },
--               { name = "weapon_pistol", price = 2500, license = "weapon" },          -- an item
--               { weapon = "pistol", label = "Pistol", price = 2500, ammo = 24 },     -- addWeapon (any weapon mode)
--               { ammoFor = "pistol", label = "Ammo (x24)", price = 120, count = 24 } }, -- rounds for a weapon they have
--     maxPerPurchase = 50,
--     accounts = { "money", "bank" },     -- how players pay (buy) or are paid (sell: the first one)
--     society = "market",                 -- optional: the money goes to (buy) or comes from (sell) this company
--     job = "police" | { police = 2 },    -- optional: only this job (minimum grade)
--     license = "weapon",                 -- optional: a license for the whole shop
--     coords = { x, y, z }, radius = 3.0, -- optional: must stand there
--   })
--   RLX.OpenShop(source, "market")        -- the list, the quantity, the payment (waits)
--   RLX.BuyFromShop(source, "market", "bread", 2, "money")   -- without the window
--   RLX.SellToShop(source, "pawn", "gold_watch", 1)
-- Hooks buyItem / sellItem (source, shop, item, count, price, account): block, or change price and count.
-- Events rlx:shopBought / rlx:shopSold (source, shop, item, count, total, account).
-- `stock` (optional) is kept in memory: it starts again at each restart.

Shops = { list = {} }

local function enabled() return Modules.on("shops") end

local function cleanAccess(v)
  if type(v) == "string" then return { [v] = 0 } end
  if type(v) ~= "table" then return nil end
  local out = {}
  for name, grade in pairs(v) do
    if type(name) == "string" then out[name] = Util.toInt(grade) or 0
    elseif type(grade) == "string" then out[grade] = 0 end
  end
  return next(out) and out or nil
end

function Shops.register(id, def, resource)
  if type(id) ~= "string" or not id:match("^[%w_%-:%.]+$") or #id > 64 then return false, "invalid shop id" end
  if type(def) ~= "table" or type(def.items) ~= "table" then return false, "items expected" end
  local items = {}
  for _, it in ipairs(def.items) do
    local price = Util.toInt(type(it) == "table" and it.price)
    local ok = type(it) == "table" and price and price >= 0
      and (type(it.name) == "string" or type(it.weapon) == "string" or type(it.ammoFor) == "string")
    if not ok then return false, "invalid shop item: " .. (#items + 1) .. ": { name, price } expected" end
    -- name: an item. weapon: a weapon given with addWeapon (ammo: rounds with it).
    -- ammoFor: rounds for a weapon the player has (count per purchase).
    local key = it.name or (it.weapon and ("weapon:" .. it.weapon)) or ("ammo:" .. it.ammoFor)
    items[#items + 1] = {
      name = key, item = it.name, weapon = it.weapon, ammoFor = it.ammoFor, ammo = Util.toInt(it.ammo) or 0, rounds = Util.toInt(it.count),
      price = price, stock = Util.toInt(it.stock), label = it.label and Util.tr(it.label) or nil,
      license = type(it.license) == "string" and it.license or nil, job = cleanAccess(it.job),
      metadata = type(it.metadata) == "table" and Util.deepCopy(it.metadata) or nil,
    }
  end
  local accounts = {}
  for _, a in ipairs(type(def.accounts) == "table" and def.accounts or { "money", "bank" }) do
    if type(a) == "string" then accounts[#accounts + 1] = a end
  end
  if #accounts == 0 then return false, "accounts expected" end
  local coords = def.coords and Util.vec(def.coords) or nil
  if def.coords and not coords then return false, "invalid coords" end
  Shops.list[id] = {
    id = id, label = tostring(Util.tr(def.label) or id):sub(1, 64), mode = def.mode == "sell" and "sell" or "buy",
    items = items, accounts = accounts, society = type(def.society) == "string" and def.society or nil,
    job = cleanAccess(def.job), license = type(def.license) == "string" and def.license or nil,
    coords = coords, radius = Util.toNumber(def.radius) or 3.0, resource = resource,
    maxPerPurchase = Util.clamp(Util.toInt(def.maxPerPurchase) or 50, 1, 1000),
  }
  return true
end

function Shops.remove(id)
  if not Shops.list[id] then return false end
  Shops.list[id] = nil
  return true
end

-- What the entry gives: its label and description.
local function labelOf(it)
  local def = it.item and Registry.items[it.item]
  if it.label then return it.label, def and def.description end
  if def then return def.label, def.description end
  local w = it.weapon and Registry.items["weapon_" .. it.weapon:lower():gsub("^weapon_", "")]
  return (w and w.label) or it.weapon or it.ammoFor or it.name, nil
end
Shops.labelOf = labelOf

local function public(s)
  local items = {}
  for i, it in ipairs(s.items) do
    items[i] = { name = it.name, label = (labelOf(it)), price = it.price, stock = it.stock,
      license = it.license, job = it.job and Util.deepCopy(it.job) or nil }
  end
  return { id = s.id, label = s.label, mode = s.mode, items = items, accounts = Util.deepCopy(s.accounts), society = s.society,
    job = s.job and Util.deepCopy(s.job) or nil, license = s.license, coords = s.coords and Util.deepCopy(s.coords) or nil, radius = s.radius }
end

function Shops.get(id)
  local s = Shops.list[tostring(id)]
  return s and public(s) or nil
end

function Shops.all(owner)
  local out = {}
  for _, s in pairs(Shops.list) do if not owner or s.resource == owner then out[#out + 1] = public(s) end end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

local function allowedJob(map, P)
  if not map then return true end
  local j, g = map[P.job], map[P.gang]
  return (j ~= nil and P.jobGrade >= j) or (g ~= nil and P.gangGrade >= g)
end

local function licenseLabel(name)
  local l = Registry.licenses[name]
  return type(l) == "table" and l.label or l or name
end

-- Can this player use the shop (job, license, place)? -> true, or false and the reason.
function Shops.canUse(src, s)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  if P:isDead() then return false, E("refused") end
  if not allowedJob(s.job, P) then return false, E("shop_denied") end
  if s.license and not P:hasLicense(s.license) then return false, E("shop_license", licenseLabel(s.license)) end
  if s.coords then
    local ped = lsmp.getPlayerPed(P.source)
    local here = ped and lsmp.getEntityCoords(ped)
    if not here or Util.distance(here, s.coords) > s.radius + 1.5 then return false, E("shop_too_far") end
  end
  return true, P
end

local function entry(s, name)
  for i, it in ipairs(s.items) do if it.name == name then return it, i end end
  return nil
end

local function accountAllowed(s, account)
  for _, a in ipairs(s.accounts) do if a == account then return true end end
  return false
end

-- One at a time: a gun item (serial number, registry: given with addWeapon),
-- a `weapon` entry, an `ammoFor` entry (a pack of rounds).
local function single(it)
  if it.weapon or it.ammoFor then return true end
  local def = Registry.items[it.item]
  if not (def and def.weapon) then return false end
  local w = WeaponList and WeaponList[it.item]
  return not (w and w.kind == "throwable")
end
Shops.single = single

local function give(P, it, count)
  if it.weapon then
    if P:hasWeapon(it.weapon) then return false, E("shop_have_weapon") end
    return P:addWeapon(it.weapon, it.ammo)
  end
  if it.ammoFor then
    if not P:hasWeapon(it.ammoFor) then return false, E("shop_need_weapon") end
    return P:addWeaponAmmo(it.ammoFor, it.rounds or 0)
  end
  if single(it) then return P:addWeapon(it.item, 0) end
  return P:addItem(it.item, count, it.metadata and Util.deepCopy(it.metadata) or nil)
end

function Shops.buy(src, id, name, count, account)
  local s = Shops.list[tostring(id)]
  if not s or s.mode ~= "buy" then return false, E("shop_unknown") end
  local ok, P = Shops.canUse(src, s)
  if not ok then return false, P end
  local it = entry(s, name)
  if not it then return false, E("shop_no_item") end
  if not allowedJob(it.job, P) then return false, E("shop_denied") end
  if it.license and not P:hasLicense(it.license) then return false, E("shop_license", licenseLabel(it.license)) end
  count = Util.toInt(count) or 1
  if count < 1 or count > s.maxPerPurchase then return false, E("invalid_amount") end
  account = account or s.accounts[1]
  if not accountAllowed(s, account) then return false, E("shop_payment") end
  local one = single(it)
  if one then count = 1 end
  if it.stock and it.stock < count then return false, E("shop_stock") end
  if it.weapon and P:hasWeapon(it.weapon) then return false, E("shop_have_weapon") end
  if it.ammoFor and not P:hasWeapon(it.ammoFor) then return false, E("shop_need_weapon") end
  local data, why = Hooks.run("buyItem", { source = P.source, shop = s.id, item = it.name, count = count, price = it.price, account = account }, { "shop", "item", "account" })
  if not data then return false, why or E("refused") end
  count = one and 1 or Util.toInt(data.count) or count
  local price = math.max(0, Util.toInt(data.price) or it.price)
  if count < 1 then return false, E("invalid_amount") end
  local total = price * count
  if it.item and not one and not P:canCarryItem(it.item, count, it.metadata) then return false, E("shop_too_heavy") end
  local steps = {}
  if total > 0 then steps[1] = { "removeAccountMoney", P.source, account, total, "shop:" .. s.id } end
  if s.society and total > 0 and Societies.list[s.society] then
    steps[#steps + 1] = { "addSocietyMoney", s.society, total, "shop:" .. s.id }
  end
  -- Last: everything before it can be put back.
  steps[#steps + 1] = { "run", function() return give(P, it, count) end }
  local done, err = Transact.run(steps)
  if not done then return false, err or E("shop_too_heavy") end
  if it.stock then it.stock = it.stock - count end
  if one and Logs and Logs.write then
    Logs.write("shops", L("log_weapon_bought"), ("%s [%s]: %s, %d $ (%s)"):format(P:getName(), P.citizenid, (labelOf(it)), total, s.id), "info")
  end
  lsmp.emit("rlx:shopBought", P.source, s.id, it.name, count, total, account)
  return true, total
end

function Shops.sell(src, id, name, count)
  local s = Shops.list[tostring(id)]
  if not s or s.mode ~= "sell" then return false, E("shop_unknown") end
  local ok, P = Shops.canUse(src, s)
  if not ok then return false, P end
  local it = entry(s, name)
  if not it or not it.item then return false, E("shop_no_item") end
  if not allowedJob(it.job, P) then return false, E("shop_denied") end
  count = Util.toInt(count) or 1
  if count < 1 or count > s.maxPerPurchase then return false, E("invalid_amount") end
  if P:getItemCount(it.item) < count then return false, E("not_enough_items") end
  local account = s.accounts[1]
  local data, why = Hooks.run("sellItem", { source = P.source, shop = s.id, item = it.name, count = count, price = it.price, account = account }, { "shop", "item", "account" })
  if not data then return false, why or E("refused") end
  count = Util.toInt(data.count) or count
  local price = math.max(0, Util.toInt(data.price) or it.price)
  if count < 1 or P:getItemCount(it.item) < count then return false, E("not_enough_items") end
  local total = price * count
  local steps = { { "removeItem", P.source, it.item, count } }
  if s.society and total > 0 then
    if not Societies.list[s.society] then return false, E("shop_unknown") end
    if Societies.getMoney(s.society) < total then return false, E("shop_no_cash") end
    steps[#steps + 1] = { "removeSocietyMoney", s.society, total, "shop-sell:" .. s.id }
  end
  if total > 0 then steps[#steps + 1] = { "addAccountMoney", P.source, account, total, "shop-sell:" .. s.id } end
  local done, err = Transact.run(steps)
  if not done then return false, err end
  if it.stock then it.stock = it.stock + count end
  lsmp.emit("rlx:shopSold", P.source, s.id, it.name, count, total, account)
  return true, total
end

---------------------------------------------------------------------------
-- The window: a menu of the items, then the quantity and the payment.
---------------------------------------------------------------------------

-- The price of an entry changed since the player read it (LSAdmin, a resource
-- that registers the shop again): said, and nothing is paid.
local function sameOffer(P, s, it)
  local now = Shops.list[s.id]
  local e = now and entry(now, it.name)
  if not e or e.price == it.price then return true end -- gone: buy and sell say it
  P:showNotification(L("shop_price_changed"), "error")
  return false
end

local function ui(src, kind, opts)
  local res, err = lsmp.callClient(src, { name = "rlx:ui", timeoutMs = 300000 }, kind, opts)
  if err or res == lsmp.null then return nil end
  return res
end

local function money(n) return Util.formatMoney(n) .. " $" end

function Shops.open(src, id)
  src = Util.toInt(src)
  local s = Shops.list[tostring(id)]
  if not s then return false, E("shop_unknown") end
  local ok, P = Shops.canUse(src, s)
  if not ok then
    if P and Players[src] then Players[src]:showNotification(P, "error") end
    return false, P
  end
  local entries = {}
  for i, it in ipairs(s.items) do
    local label, description = labelOf(it)
    local known = it.weapon or it.ammoFor or Registry.items[it.item] ~= nil
    local have = s.mode == "sell" and it.item and P:getItemCount(it.item) or nil
    if known and allowedJob(it.job, P) and (s.mode == "buy" or (have or 0) > 0) then
      local right = money(it.price)
      if it.stock then right = right .. " · " .. L("shop_left", it.stock) end
      if have then right = right .. " · x" .. have end
      entries[#entries + 1] = { label = label, rightLabel = right, value = i, description = description,
        disabled = (it.stock ~= nil and it.stock < 1 and s.mode == "buy") or nil }
    end
  end
  if #entries == 0 then
    local why = s.mode == "sell" and L("shop_nothing_to_sell") or L("shop_no_item")
    P:showNotification(why, "info")
    return false, why
  end
  local acc = Registry.accounts
  local subtitle = s.mode == "sell" and L("shop_sell_subtitle")
    or ("%s: %s"):format(acc.money and acc.money.label or "money", money(P:getAccountMoney("money")))
  local index = ui(src, "menu", { title = s.label, subtitle = subtitle, items = entries })
  local it = index and s.items[Util.toInt(index) or -1]
  if not it then return false end
  local label = labelOf(it)
  if s.mode == "sell" then
    local have = P:getItemCount(it.item)
    local a = ui(src, "input", { title = label, submit = L("shop_sell"),
      fields = { { name = "count", label = L("shop_quantity"), type = "number", default = have, min = 1, max = math.min(have, s.maxPerPurchase), required = true } } })
    if not a then return false end
    if not sameOffer(P, s, it) then return false, L("shop_price_changed") end
    local okS, res = Shops.sell(src, s.id, it.name, a.count)
    if okS then P:showNotification(L("shop_sold", Util.toInt(a.count) or 1, label, money(res)), "success")
    else P:showNotification(res, "error") end
    return okS, res
  end
  local options = {}
  for _, name in ipairs(s.accounts) do options[#options + 1] = { label = acc[name] and acc[name].label or name, value = name } end
  local fields = {}
  if not single(it) then
    fields[#fields + 1] = { name = "count", label = L("shop_quantity"), type = "number", default = 1, min = 1,
      max = math.min(s.maxPerPurchase, it.stock or s.maxPerPurchase), required = true }
  end
  if #options > 1 then fields[#fields + 1] = { name = "account", label = L("shop_payment_field"), type = "select", options = options } end
  local count, account = 1, s.accounts[1]
  if #fields > 0 then
    local a = ui(src, "input", { title = label, submit = L("shop_buy"), fields = fields })
    if not a then return false end
    count = Util.toInt(a.count) or 1
    account = a.account or account
  end
  if count < 1 or count > s.maxPerPurchase then return false, E("invalid_amount") end
  if not sameOffer(P, s, it) then return false, L("shop_price_changed") end
  local okB, res = Shops.buy(src, s.id, it.name, count, account)
  if okB then P:showNotification(L("shop_bought", count, label, money(res)), "success")
  else P:showNotification(res, "error") end
  return okB, res
end

lsmp.on("resourceStop", function(name)
  if name == "rlx" then return end
  for id, s in pairs(Shops.list) do if s.resource == name then Shops.list[id] = nil end end
end)
