-- RLX Basics (server): basic items and examples of how to use RLX.
-- Copy it to start your own resource.

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "/pay and the city hall.",
  items = "Food, papers, repair kits and crafts.",
  characters = "Eating and drinking change the statuses.",
  players = "Uses consumables on the player.",
  registry = "Adds its items, recipes and workbenches.",
})

---------------------------------------------------------------------------
-- Usable items
---------------------------------------------------------------------------

-- Food and drinks: one line each. hunger / thirst / stress: what the item
-- gives (statuses of RLX), the animation and the object in the hand while
-- eating or drinking (RLX.ProgressBar), the label and weight of a new item.
-- Add yours here (or RLX.RegisterItem + this same function in your resource).
local EAT = { dict = "mp_player_inteat@burger", clip = "mp_player_int_eat_burger", flag = 49 }
local DRINK = { dict = "mp_player_intdrink", clip = "loop_bottle", flag = 49 }
local HAND = 18905 -- left hand
local Consumables = {
  bread    = { hunger = 35, anim = EAT, prop = "prop_sandwich_01" },
  water    = { thirst = 40, anim = DRINK, prop = "prop_ld_flow_bottle", drink = true },
  sandwich = { hunger = 45, anim = EAT, prop = "prop_sandwich_01", item = { label = { en = "Sandwich", fr = "Sandwich" }, weight = 300 } },
  burger   = { hunger = 60, anim = EAT, prop = "prop_cs_burger_01", item = { label = { en = "Burger", fr = "Burger" }, weight = 350 } },
  chocolate = { hunger = 20, stress = -10, anim = EAT, prop = "prop_choc_ego", item = { label = { en = "Chocolate bar", fr = "Barre de chocolat" }, weight = 80 } },
  cola     = { thirst = 35, anim = DRINK, prop = "prop_ecola_can", drink = true, item = { label = { en = "Cola", fr = "Soda" }, weight = 330 } },
  coffee   = { thirst = 20, stress = -15, anim = DRINK, prop = "p_amb_coffeecup_01", drink = true, item = { label = { en = "Coffee", fr = "Café" }, weight = 250 } },
  orange_juice = { thirst = 45, anim = DRINK, prop = "prop_food_juice01", drink = true, item = { label = { en = "Orange juice", fr = "Jus d'orange" }, weight = 330 } },
}

local function consume(source, item, c)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  local ok = RLX.ProgressBar(source, { label = c.drink and T("drinking") or T("eating"), duration = c.duration or 3500,
    anim = c.anim, prop = c.prop and { model = c.prop, bone = HAND, offset = { x = 0.12, y = 0.028, z = 0.001 }, rotation = { x = 10.0, y = 175.0, z = 0.0 } } or nil,
    disable = { combat = true, car = false, move = false } })
  if not ok then return end
  if not xPlayer.removeItem(item.name, 1, item.slot) then return end
  if c.hunger then xPlayer.addStatus("hunger", c.hunger) end
  if c.thirst then xPlayer.addStatus("thirst", c.thirst) end
  if c.stress then pcall(xPlayer.addStatus, "stress", c.stress) end
  xPlayer.triggerEvent("rlx_basics:consume", item.name)
end

for name, c in pairs(Consumables) do
  if c.item then RLX.RegisterItem(name, { label = c.item.label, weight = c.item.weight, usable = true, close = true }) end
  RLX.RegisterUsableItem(name, function(source, item) consume(source, item, c) end)
end

RLX.RegisterUsableItem("bandage", function(source, item)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  -- A progress bar (the player can cancel it with X).
  if not RLX.ProgressBar(source, { label = T("bandage_progress"), duration = 3000, anim = { dict = "missheistdockssetup1clipboard@idle_a", clip = "idle_a" } }) then return end
  if xPlayer.removeItem("bandage", 1, item.slot) then
    xPlayer.triggerEvent("rlx_basics:bandage")
  end
end)

RLX.RegisterUsableItem("repairkit", function(source, item)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  if not RLX.ProgressBar(source, { label = T("repair_progress"), duration = 6000, anim = { dict = "mini@repair", clip = "fixing_a_player" } }) then return end
  -- Still the kit after the 6 s? (dropped or given meanwhile: no repair)
  if xPlayer.getItemCount("repairkit") < 1 then return end
  -- The client repairs the closest vehicle and says whether there was one.
  local repaired = lsmp.callClient(source, "rlx_basics:repair")
  if repaired then
    -- That very kit, or another one if it moved.
    if not xPlayer.removeItem("repairkit", 1, item.slot) then xPlayer.removeItem("repairkit", 1) end
  else
    xPlayer.showNotification(T("no_vehicle_near"), "error")
  end
end)

-- Papers (RLX documents module: ID card, license cards, registration papers).
-- Each copy carries its holder: using one shows that holder's card (with the
-- portrait rendered by the game), to you and to the closest person.
local function showPaper(source, item)
  local x = RLX.GetPlayer(source)
  local card = x and RLX.GetDocumentCard(item and item.metadata)
  if not card then return end
  RLX.ShowCard(source, card)
  local near = x.coords and RLX.GetClosestPlayer(x.coords, 3.0, source)
  if near then
    RLX.ShowCard(near, card)
    x.showNotification(T("card_shown"), "info")
  end
end
for _, name in ipairs({ "id_card", "license_card", "vehicle_papers", "badge" }) do RLX.RegisterUsableItem(name, showPaper) end

-- A bulletproof vest: put on (a few seconds), full armor, the vest is used up.
RLX.RegisterUsableItem("armor_vest", function(source, item)
  local x = RLX.GetPlayer(source)
  if not x then return end
  if not RLX.ProgressBar(source, { label = T("vest_putting"), duration = 3500, anim = { dict = "clothingshirt", clip = "try_shirt_positive_d", flag = 49 },
    disable = { move = true, combat = true } }) then return end
  if not x.removeItem("armor_vest", 1, item.slot) then return end
  local ped = lsmp.getPlayerPed(source)
  local set = lsmp.setPedArmour
  if not (set and ped and pcall(set, ped, 100)) then lsmp.emitClient(source, "rlx_basics:armor", 100) end
end)

---------------------------------------------------------------------------
-- City hall: new papers for those who lost theirs (BasicsConfig.cityHall).
---------------------------------------------------------------------------

-- Returns the account that paid, or false (told why).
local function pay(x, price, reason)
  if price <= 0 then return "money" end
  for _, acc in ipairs({ "money", "bank" }) do
    if x.getAccountMoney(acc) >= price and x.removeAccountMoney(acc, price, reason) then return acc end
  end
  x.showNotification(T("no_money"), "error")
  return false
end

local function cityHall(source)
  local x = RLX.GetPlayer(source)
  if not x then return end
  local p = BasicsConfig.cityHall.prices
  local items = { { label = T("hall_id"), rightLabel = p.id .. " $", value = "id" } }
  for _, l in ipairs(x.getLicenses() or {}) do
    items[#items + 1] = { label = T("hall_license", l.label), rightLabel = p.license .. " $", value = "lic:" .. l.name }
  end
  for _, v in ipairs(x.getVehicles() or {}) do
    items[#items + 1] = { label = T("hall_papers", v.plate), rightLabel = p.papers .. " $", value = "veh:" .. v.plate }
  end
  local choice = RLX.OpenMenu(source, { title = T("hall_title"), subtitle = T("hall_subtitle"), items = items })
  if not choice then return end
  local ok, why, paid, price
  if choice == "id" then
    price = p.id
    paid = pay(x, price, "cityhall:id")
    if not paid then return end
    ok, why = RLX.IssueIdCard(source)
  elseif choice:find("^lic:") then
    price = p.license
    paid = pay(x, price, "cityhall:license")
    if not paid then return end
    ok, why = RLX.IssueLicenseCard(source, choice:sub(5))
  elseif choice:find("^veh:") then
    price = p.papers
    paid = pay(x, price, "cityhall:papers")
    if not paid then return end
    ok, why = RLX.IssueVehiclePapers(source, choice:sub(5))
  end
  -- No paper (no room for it, refused by a hook...): the money back where it came from.
  -- They get it even if they left meanwhile.
  if not ok and paid and price > 0 and not x.addAccountMoney(paid, price, "cityhall:refund") then
    RLX.AddAccountMoneyOffline(x.citizenid, paid, price, "cityhall:refund")
  end
  x.showNotification(ok and T("hall_done") or (why or T("hall_failed")), ok and "success" or "error")
end

if BasicsConfig.cityHall and RLX.IsModuleEnabled("documents") then
  RLX.RegisterMoneyReason("cityhall", { en = "City hall", fr = "Mairie" })
  local c = BasicsConfig.cityHall.coords
  RLX.AddPoint({ id = "cityhall", coords = c, radius = 1.6, text = T("hall_open"),
    marker = { type = 29, size = { x = 0.55, y = 0.55, z = 0.55 }, color = { r = 61, g = 139, b = 255, a = 150 }, rotate = true, offsetZ = 0.2 },
  }, function(source, action) if action == "press" then cityHall(source) end end)
  RLX.AddBlip({ id = "cityhall", coords = c, sprite = 419, color = 0, scale = 0.75, label = T("hall_title") })
end

-- (The shops are in rlx_shops: an interaction point, a blip and a menu,
-- the same pattern you can copy for your own counters.)

---------------------------------------------------------------------------
-- /pay <player> <amount>: give cash to someone next to you
---------------------------------------------------------------------------

RLX.RegisterCommand("pay", {
  help = T("pay_help"),
  permission = false,
  console = false,
  params = { { name = "player", type = "player" }, { name = "amount", type = "int" } },
}, function(ctx, args)
  local me, target = ctx.player, RLX.GetPlayer(args.player)
  if not me or not target or args.player == ctx.source then return ctx.reply(T("bad_player"), "error") end
  if args.amount <= 0 then return ctx.reply(T("bad_amount"), "error") end
  -- Close enough? (positions known by the server)
  local a, b = me.coords, target.coords
  if not a or not b or math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) > 4.0 then
    return ctx.reply(T("too_far"), "error")
  end
  -- Both, or nothing: the other person may have no room for the cash.
  local ok, err = RLX.Transaction(function(tx)
    tx.removeMoney(ctx.source, args.amount, "pay")
    tx.addMoney(args.player, args.amount, "pay")
  end)
  if not ok then return ctx.reply(err or T("no_money"), "error") end
  ctx.reply(T("paid", args.amount, target.name), "success")
  target.showNotification(T("got_paid", me.name, args.amount), "success")
end)

---------------------------------------------------------------------------
-- Examples (disabled): uncomment them to try
---------------------------------------------------------------------------

-- A new job, with a society account, added while the server runs:
-- RLX.RegisterJob("taxi", {
--   label = { en = "Taxi", fr = "Taxi" }, defaultDuty = true, society = true,
--   grades = { { grade = 0, name = "driver", label = "Driver", salary = 80 }, { grade = 1, name = "boss", label = "Boss", salary = 150, isBoss = true } },
-- })

-- Your own method on every player, usable by every resource:
-- RLX.AddPlayerMethod("getFullTitle", function(xPlayer)
--   return xPlayer.job.grade_label .. " " .. xPlayer.name
-- end)

-- A hook: no more than 50,000 $ of dirty money at once.
-- RLX.AddHook("addMoney", function(data)
--   if data.account == "black_money" and data.amount > 50000 then return false, "limit" end
-- end)

-- An event: someone has just chosen their character.
-- RLX.On("playerLoaded", function(source, charId, citizenid)
--   local xPlayer = RLX.GetPlayer(source)
--   lsmp.log(xPlayer.name .. " arrived (" .. xPlayer.job.label .. ")")
-- end)

-- Your own table, in RLX's database (works even in the sandbox):
-- lsmp.createThread(function()
--   RLX.DB.query("CREATE TABLE IF NOT EXISTS my_table (citizenid VARCHAR(16), note TEXT)")
-- end)
