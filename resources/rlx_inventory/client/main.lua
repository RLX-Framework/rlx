-- RLX Inventory: the inventory window (Tab by default, /inventory in the chat).
-- Uses only RLX's public API. The server checks every action.

if lsmp.gameType() ~= "MP" then return end

local PAGE_URL = "rsc://rlx_inventory/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 50 }), PAGE_URL)
local open = false

page:on("load", function()
  local lang = RLX.GetLocale() or "en"
  page:emit("init", { texts = Locales[lang] or Locales.en, lang = lang })
end)
page:on("log", function(text) lsmp.log("[page] " .. tostring(text)) end)

local stashOpen = false

local function showWith(stash)
  if not RLX.IsPlayerLoaded() or RLX.IsDead() then return end
  local d = RLX.GetPlayerData()
  if not d then return end
  open = true
  stashOpen = stash ~= nil
  local inv = RLX.GetConfig("Inventory") or {}
  -- (false, not nil: a message to a page cannot have holes)
  page:emit("open", d.inventory, d.weight, d.maxWeight, d.accounts, stash or false, inv.slots or 40)
  page:setFocus(true)
end

-- The key: the glovebox sitting in your vehicle, the trunk behind it, a bag on
-- the ground at your feet, otherwise the inventory and the ground.
local function show()
  if open or not RLX.IsPlayerLoaded() or RLX.IsDead() then return end
  local id = InventoryConfig.vehicleStashes ~= false and RLX.GetVehicleStash() or nil
  if id and RLX.OpenStash(id) then return end -- shown on rlx:inventory:openStash
  local bag = RLX.GetNearbyDrop()
  if type(bag) == "string" and RLX.OpenStash(bag) then return end
  showWith(nil)
end

local function hide()
  if not open then return end
  open = false
  page:emit("close")
  page:setFocus(false)
  if stashOpen then
    stashOpen = false
    lsmp.createThread(function() RLX.CloseStash() end)
  end
end

-- A stash opened by the server or a resource (RLX.OpenStash).
lsmp.on("rlx:inventory:openStash", function(stash)
  if open then
    stashOpen = true
    page:emit("stash", stash)
  else
    showWith(stash)
  end
end)
lsmp.on("rlx:stashChanged", function(stash) if stashOpen then page:emit("stash", stash) end end)
-- Closed by the server (a bag emptied): the ground again on the right.
lsmp.on("rlx:stashClosed", function()
  if open and stashOpen then
    stashOpen = false
    page:emit("stash", false)
  end
end)

page:on("deposit", function(slot, count) return RLX.StashDeposit(slot, count) == true end)
page:on("take", function(slot, count, toPos) return RLX.StashTake(slot, count, toPos or nil) == true end)

page:on("close", hide)
page:on("focusLost", hide)

-- The closest player, within giving range.
local function target()
  local inv = RLX.GetConfig("Inventory") or {}
  local id = RLX.GetClosestPlayer(inv.giveDistance or 3.0)
  if not id then RLX.ShowNotification((Locales[RLX.GetLocale() or "en"] or Locales.en).nobody_near, "error") end
  return id
end

page:on("use", function(slot)
  local res = RLX.UseItem(slot)
  if type(res) == "table" and res.close then hide() end
  return res ~= nil and res ~= false
end)

page:on("give", function(slot, count)
  local id = target()
  if not id then return false end
  return RLX.GiveItem(id, slot, count) == true
end)

-- Move a stack to a box, split it, drop it on the ground.
page:on("move", function(slot, toPos) return RLX.MoveItem(slot, toPos) == true end)
page:on("split", function(slot, count, toPos) return RLX.SplitItem(slot, count, toPos or nil) == true end)
page:on("drop", function(slot, count)
  local ok = RLX.DropItem(slot, count) == true
  -- Dropped on "the ground" side: the bag now shows there.
  if ok and open and not stashOpen then
    local bag = RLX.GetNearbyDrop()
    if type(bag) == "string" then RLX.OpenStash(bag) end
  end
  return ok
end)

page:on("giveMoney", function(amount)
  local id = target()
  if not id then return false end
  return RLX.GiveMoney(id, amount) == true
end)

-- Updates while the window is open.
lsmp.on("rlx:inventoryChanged", function(items, weight, maxWeight) page:emit("inventory", items, weight, maxWeight) end)
lsmp.on("rlx:setAccountMoney", function()
  local d = RLX.GetPlayerData()
  if d then page:emit("accounts", d.accounts) end
end)
lsmp.on("rlx:inventory:open", show)
lsmp.on("rlx:inventory:close", hide)
lsmp.on("rlx:playerLogout", hide)
lsmp.on("rlx:dead", hide)

-- /inventory in the chat, or inventory in the F8 console.
RLX.RegisterCommand("inventory", { help = (Locales[RLX.GetLocale() or "en"] or Locales.en).inv_help }, function() show() end)

-- The key: the "inventory" action of the player's settings (Tab by default).
RLX.OnKey("inventory", function()
  if not open then lsmp.createThread(show) end
end)

-- Keys 1-5 (the core uses the item): the five first boxes, for a moment.
lsmp.on("rlx:key", function(name, down)
  if not down or open or not name:match("^hotbar%d$") then return end
  local w = RLX.GetConfig("Weapons")
  if type(w) ~= "table" or w.mode ~= "items" or not w.hotbar or not RLX.IsPlayerLoaded() or RLX.IsDead() then return end
  -- (a moment later: the inventory has changed by then)
  lsmp.createThread(function()
    lsmp.wait(150)
    local d = RLX.GetPlayerData()
    if d and not open then page:emit("hotbar", d.inventory or {}) end
  end)
end)

lsmp.onTick(function()
  if open then
    -- No shooting or aiming while the window is open.
    disableControlAction(0, 24, true)
    disableControlAction(0, 25, true)
  end
end)

RLX.RegisterProvider("inventory")
