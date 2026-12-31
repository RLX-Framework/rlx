-- RLX Properties (server): the doors, the menus and the blips of the homes.
-- Owners, keys, prices and entering are the RLX core's (RLX.AddProperty,
-- RLX.BuyProperty, RLX.EnterProperty...): another resource can use them
-- without this one, or replace this one.

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Keys and locks are paid.",
  players = "Moves the player in and out.",
  properties = "Buys, opens and shares the homes.",
  stashes = "Opens the storage of the home.",
})

local T = RLX.Translator(Locales)
local C = PropertiesConfig

local function fmt(n)
  local s = tostring(math.tointeger(n) or n)
  return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

local function core(key) return (RLX.GetConfig("Properties") or {})[key] end

-- May this player force a door (a job of Config.Properties.raidJobs, on duty)?
local function canRaid(x)
  local min = (core("raidJobs") or {})[x.job.name]
  return min ~= nil and x.job.grade >= min and x.job.onDuty == true
end

---------------------------------------------------------------------------
-- Doors and blips
---------------------------------------------------------------------------

local doorMenu

-- The players in game who own it or hold a key of it.
local function holdersOnline(p)
  local out = {}
  for _, pl in ipairs(RLX.GetPlayers() or {}) do
    if pl.citizenid == p.owner or RLX.HasPropertyAccess(pl.source, p.id) then out[#out + 1] = pl.source end
  end
  return out
end

local function keyItems() return core("keyItems") ~= false and RLX.GetItem("house_key") ~= nil end

-- Pays from the bank (Config.Properties.account): true, or false (told why).
local function pay(x, amount, reason)
  if amount <= 0 then return true end
  if x.removeAccountMoney(core("account") or "bank", amount, reason) then return true end
  x.showNotification(T("no_money"), "error")
  return false
end

-- What was paid for could not be done: the money back, even if they left meanwhile.
local function refund(x, amount, reason)
  if amount <= 0 then return end
  local account = core("account") or "bank"
  if not x.addAccountMoney(account, amount, reason) then
    RLX.AddAccountMoneyOffline(x.citizenid, account, amount, reason)
  end
end

-- New locks: every key made before opens nothing; the owner gets the new key.
local function changeLocks(source, x, p)
  local price = core("locksPrice") or 0
  if not RLX.Confirm(source, { title = T("locks"), text = T("locks_confirm", fmt(price)) }) then return false end
  -- Without room for the new key, they would pay and have no key left at all.
  if keyItems() and not x.canCarryItem("house_key", 1) then x.showNotification(T("no_room"), "error"); return false end
  if not pay(x, price, "property-locks:" .. p.id) then return false end
  local ok, why = RLX.ChangePropertyLocks(p.id)
  if not ok then
    refund(x, price, "property-locks:" .. p.id)
    x.showNotification(why or "?", "error")
    return false
  end
  x.showNotification(T("locks_done"), "success")
  return true
end

local function refresh(id)
  local p = RLX.GetProperty(id)
  if not p then
    RLX.RemovePoint("prop_" .. id)
    RLX.RemoveBlip("prop_sale_" .. id)
    RLX.RemoveBlip("prop_own_" .. id)
    return
  end
  RLX.AddPoint({
    id = "prop_" .. id, coords = p.entrance, radius = 1.2, text = T("door", p.label), onFoot = true,
    marker = { type = 2, size = { x = 0.25, y = 0.25, z = 0.2 }, color = { r = 61, g = 139, b = 255, a = 150 }, rotate = true, offsetZ = 0.2 },
  }, function(source, action) if action == "press" then doorMenu(source, id) end end)
  local b = C.blips
  if p.forSale and b.forSale.show then
    RLX.AddBlip({ id = "prop_sale_" .. id, coords = p.entrance, sprite = b.forSale.sprite, color = b.forSale.color, scale = b.forSale.scale, label = T("for_sale", p.label) })
  else
    RLX.RemoveBlip("prop_sale_" .. id)
  end
  local players = p.owner and holdersOnline(p) or {}
  if #players > 0 then
    RLX.AddBlip({ id = "prop_own_" .. id, coords = p.entrance, sprite = b.owned.sprite, color = b.owned.color, scale = b.owned.scale,
      label = T("blip_owned", p.label), players = players })
  else
    RLX.RemoveBlip("prop_own_" .. id)
  end
end

local function refreshAll()
  for _, p in ipairs(RLX.GetProperties() or {}) do refresh(p.id) end
end

RLX.On("propertyChanged", function(id) refresh(id) end)
RLX.On("propertyRemoved", function(id) refresh(id) end)
-- The "home" blips follow who is in game.
RLX.On("playerLoaded", function() refreshAll() end)
RLX.On("playerLogout", function() refreshAll() end)

---------------------------------------------------------------------------
-- At the door, outside
---------------------------------------------------------------------------

local function ring(source, x, p)
  local inside = {}
  for _, pl in ipairs(RLX.GetPlayers() or {}) do
    if pl.source ~= source and RLX.GetPlayerProperty(pl.source) == p.id and RLX.HasPropertyAccess(pl.source, p.id) then
      inside[#inside + 1] = pl.source
    end
  end
  if #inside == 0 then return x.showNotification(T("nobody_home"), "info") end
  for _, host in ipairs(inside) do
    local yes = RLX.RequestPlayer(host, { title = T("ring_title"), text = T("ring_text", x.name), icon = "user", timeout = C.ringSeconds })
    if yes then
      local ok, why = RLX.EnterProperty(source, p.id, { force = true })
      if not ok then x.showNotification(why, "error") end
      return
    end
  end
  x.showNotification(T("ring_refused"), "info")
end

local function raid(source, x, p)
  if not RLX.ProgressBar(source, { label = T("raiding"), duration = C.raidSeconds * 1000, anim = { dict = "missheistfbisetup1", clip = "hassle_intro_loop_f", flag = 49 },
    disable = { move = true, combat = true } }) then return end
  local again = RLX.GetPlayer(source)
  if not again or not canRaid(again) then return end
  local ok, why = RLX.EnterProperty(source, p.id, { force = true })
  if not ok then return x.showNotification(why, "error") end
  RLX.Log("properties", T("raid"), ("%s [%s] (%s) -> %s (%s)"):format(x.name, x.citizenid, x.job.name, p.label, p.id), "warning")
end

doorMenu = function(source, id)
  local x = RLX.GetPlayer(source)
  local p = RLX.GetProperty(id)
  if not x or not p then return end
  local has = RLX.HasPropertyAccess(source, id)
  local items = {}
  if p.forSale then
    items[#items + 1] = { label = T("buy"), rightLabel = fmt(p.price) .. " $", value = "buy", description = p.interiorLabel }
    items[#items + 1] = { label = T("visit"), value = "visit" }
  end
  if has then
    items[#items + 1] = { label = T("enter"), value = "enter" }
    items[#items + 1] = { label = p.locked and T("unlock") or T("lock"), value = "lock" }
  elseif p.owner then
    if p.locked then items[#items + 1] = { label = T("ring"), value = "ring" }
    else items[#items + 1] = { label = T("enter"), value = "enter" } end
    if p.locked and canRaid(x) then items[#items + 1] = { label = T("raid"), value = "raid" } end
    -- The owner lost their keys: a locksmith changes the locks.
    if p.owner == x.citizenid and keyItems() then
      items[#items + 1] = { label = T("locksmith"), rightLabel = fmt(core("locksPrice") or 0) .. " $", value = "locksmith" }
    end
  end
  if #items == 0 then return end
  local choice = RLX.OpenMenu(source, { title = p.label, subtitle = p.owner and p.interiorLabel or T("owner_none"), items = items })
  if not choice then return end
  p = RLX.GetProperty(id)
  if not p then return end
  if choice == "buy" then
    if not RLX.Confirm(source, { title = p.label, text = T("buy_confirm", p.label, fmt(p.price)) }) then return end
    local ok, res = RLX.BuyProperty(source, id)
    x.showNotification(ok and T("bought", p.label) or res, ok and "success" or "error")
  elseif choice == "visit" and p.forSale then
    local ok, why = RLX.EnterProperty(source, id, { force = true })
    if not ok then x.showNotification(why, "error") end
  elseif choice == "enter" then
    local ok, why = RLX.EnterProperty(source, id)
    if not ok then x.showNotification(why, "error") end
  elseif choice == "lock" and RLX.HasPropertyAccess(source, id) then
    RLX.SetPropertyLocked(id, not p.locked)
    x.showNotification(p.locked and T("unlocked") or T("locked"), "success")
  elseif choice == "locksmith" and p.owner == x.citizenid then changeLocks(source, x, p)
  elseif choice == "ring" then ring(source, x, p)
  elseif choice == "raid" and canRaid(x) then raid(source, x, p) end
end

---------------------------------------------------------------------------
-- Inside: the door (leave, storage, wardrobe, manage)
---------------------------------------------------------------------------

local function wardrobe(source)
  if lsmp.getResourceState("rlx_clotheshop") ~= "started" then return end
  lsmp.call("rlx_clotheshop:wardrobe", source)
end

-- Keys as items: copies of the key, and new locks.
local function keyItemsMenu(source, x, p)
  local copy = core("keyCopyPrice") or 0
  local choice = RLX.OpenMenu(source, { title = T("keys"), subtitle = p.label, items = {
    { label = T("key_copy"), rightLabel = fmt(copy) .. " $", value = "copy", description = T("key_copy_help") },
    { label = T("locks"), rightLabel = fmt(core("locksPrice") or 0) .. " $", value = "locks", description = T("locks_help") },
  } })
  if choice == "copy" then
    if not pay(x, copy, "property-key:" .. p.id) then return end
    local ok, why = RLX.GivePropertyKey(p.id, source)
    if not ok then refund(x, copy, "property-key:" .. p.id) end
    x.showNotification(ok and T("key_copied") or why or "?", ok and "success" or "error")
  elseif choice == "locks" then changeLocks(source, x, p) end
end

local function keysMenu(source, x, p)
  if keyItems() then return keyItemsMenu(source, x, p) end
  while true do
    p = RLX.GetProperty(p.id)
    if not p or p.owner ~= x.citizenid then return end
    local items = { { label = T("give_key"), value = "give" } }
    for _, cid in ipairs(p.keys) do
      local c = RLX.GetCharacter(cid)
      items[#items + 1] = { label = T("remove_key", c and (c.firstname .. " " .. c.lastname) or cid), value = "rm:" .. cid }
    end
    if #p.keys == 0 then items[#items + 1] = { label = T("no_keys"), disabled = true } end
    local choice = RLX.OpenMenu(source, { title = T("keys"), subtitle = p.label, items = items })
    if not choice then return end
    if choice == "give" then
      -- The closest person in the same home (other instances share the same place).
      local target
      for _, n in ipairs(RLX.GetPlayersInRadius(RLX.GetPlayerCoords(source), 3.0, source) or {}) do
        if RLX.GetPlayerProperty(n.source) == p.id and RLX.IsPlayerLoaded(n.source) then target = n.source; break end
      end
      local tx = target and RLX.GetPlayer(target)
      if not tx then x.showNotification(T("nobody_near"), "error")
      else
        local ok, why = RLX.GivePropertyKey(p.id, tx.citizenid)
        if ok then
          x.showNotification(T("key_given", tx.name), "success")
          tx.showNotification(T("key_got", p.label), "info")
        else x.showNotification(why, "error") end
      end
    else
      local cid = choice:match("^rm:(.+)$")
      if cid and RLX.RemovePropertyKey(p.id, cid) then x.showNotification(T("key_removed"), "success") end
    end
  end
end

local function manage(source, x, p)
  local back = math.floor(p.price * (core("sellPercent") or 60) / 100)
  local choice = RLX.OpenMenu(source, { title = T("manage"), subtitle = p.label, items = {
    { label = T("keys"), value = "keys" },
    { label = p.locked and T("unlock") or T("lock"), value = "lock" },
    { label = T("sell", fmt(back)), value = "sell", disabled = p.price <= 0 or nil },
  } })
  if choice == "keys" then keysMenu(source, x, p)
  elseif choice == "lock" then
    RLX.SetPropertyLocked(p.id, not p.locked)
    x.showNotification(p.locked and T("unlocked") or T("locked"), "success")
  elseif choice == "sell" then
    if not RLX.Confirm(source, { title = p.label, text = T("sell_confirm", p.label, fmt(back)) }) then return end
    local ok, res = RLX.SellProperty(source, p.id)
    x.showNotification(ok and T("sold", fmt(res)) or res, ok and "success" or "error")
  end
end

lsmp.onClient("rlx_properties:door", function(source)
  local x = RLX.GetPlayer(source)
  local id = RLX.GetPlayerProperty(source)
  local p = id and RLX.GetProperty(id)
  if not x or not p then return end
  local has = RLX.HasPropertyAccess(source, id)
  local items = { { label = T("leave"), value = "leave" } }
  if has or canRaid(x) then items[#items + 1] = { label = T("stash"), value = "stash" } end
  if has and lsmp.getResourceState("rlx_clotheshop") == "started" then items[#items + 1] = { label = T("wardrobe"), value = "wardrobe" } end
  if p.owner == x.citizenid then items[#items + 1] = { label = T("manage"), value = "manage" } end
  local choice = RLX.OpenMenu(source, { title = p.label, items = items })
  if choice == "leave" then RLX.ExitProperty(source)
  elseif choice == "stash" then
    local ok, why = RLX.OpenStash(source, "property:" .. id)
    if not ok then x.showNotification(why, "error") end
  elseif choice == "wardrobe" then wardrobe(source)
  elseif choice == "manage" then manage(source, x, p) end
end)

lsmp.onClient("rlx_properties:stash", function(source)
  local id = RLX.GetPlayerProperty(source)
  if not id then return end
  local ok, why = RLX.OpenStash(source, "property:" .. id)
  if not ok then RLX.Notify(source, why, "error") end
end)

lsmp.onClient("rlx_properties:wardrobe", function(source)
  if RLX.GetPlayerProperty(source) and RLX.HasPropertyAccess(source, RLX.GetPlayerProperty(source)) then wardrobe(source) end
end)

---------------------------------------------------------------------------
-- Staff: /property
---------------------------------------------------------------------------

local function interiorOptions()
  local out = {}
  for _, i in ipairs(RLX.GetPropertyInteriors() or {}) do out[#out + 1] = { label = i.label, value = i.key } end
  return out
end

local function create(source, x)
  local a = RLX.Input(source, { title = T("admin_create"), fields = {
    { name = "label", label = T("admin_label"), type = "text", maxLength = 48, required = true },
    { name = "interior", label = T("admin_interior"), type = "select", options = interiorOptions() },
    { name = "price", label = T("admin_price"), type = "number", min = 0, default = 50000 },
    { name = "id", label = T("admin_id"), type = "text", maxLength = 32 },
  } })
  if not a then return end
  local at = RLX.GetPlayerCoords(source)
  if not at then return end
  local wanted = a.id and tostring(a.id):lower():gsub("[^%w_%-]", "") or ""
  local id, err = RLX.AddProperty({ id = wanted ~= "" and wanted or nil, label = a.label, interior = a.interior, price = math.tointeger(tonumber(a.price)) or 0, entrance = at })
  if not id then return x.showNotification(err, "error") end
  x.showNotification(T("admin_created", id), "success")
  RLX.Log("properties", T("admin_create"), ("%s [%s]: %s (%s)"):format(x.name, x.citizenid, a.label, id), "info")
end

local function edit(source, x, p)
  local choice = RLX.OpenMenu(source, { title = p.label, subtitle = p.owner and T("owner_of", p.owner) or T("owner_none"), items = {
    { label = T("admin_goto"), value = "goto" },
    { label = T("admin_move"), value = "move" },
    { label = T("admin_owner"), value = "owner" },
    { label = T("admin_delete"), value = "delete" },
  } })
  if choice == "goto" then
    RLX.SetPlayerCoords(source, p.entrance, { heading = p.entrance.heading })
  elseif choice == "move" then
    local at = RLX.GetPlayerCoords(source)
    if at and RLX.AddProperty({ id = p.id, label = p.label, interior = p.interior, price = p.price, entrance = at }) then x.showNotification(T("admin_moved"), "success") end
  elseif choice == "owner" then
    local a = RLX.Input(source, { title = T("admin_owner"), fields = { { name = "cid", label = "Citizen ID", type = "text", maxLength = 16, default = p.owner or "" } } })
    if not a then return end
    local cid = tostring(a.cid or ""):upper():gsub("%s", "")
    local ok, why = RLX.SetPropertyOwner(p.id, cid ~= "" and cid or nil)
    x.showNotification(ok and (cid ~= "" and T("owner_of", cid) or T("owner_none")) or why, ok and "success" or "error")
  elseif choice == "delete" then
    if RLX.Confirm(source, { title = p.label, text = T("admin_delete_confirm", p.label) }) and RLX.RemoveProperty(p.id) then
      x.showNotification(T("admin_deleted"), "success")
      RLX.Log("properties", T("admin_delete"), ("%s [%s]: %s (%s)"):format(x.name, x.citizenid, p.label, p.id), "warning")
    end
  end
end

RLX.RegisterCommand(C.command, { help = T("admin_help"), permission = C.permission, console = false }, function(ctx)
  local source, x = ctx.source, ctx.player
  local all = RLX.GetProperties() or {}
  local choice = RLX.OpenMenu(source, { title = T("admin_title"), items = {
    { label = T("admin_create"), value = "create" },
    { label = T("admin_list", #all), value = "list", disabled = #all == 0 or nil },
  } })
  if choice == "create" then create(source, x)
  elseif choice == "list" then
    local here = RLX.GetPlayerCoords(source)
    table.sort(all, function(a, b)
      local da = here and ((a.entrance.x - here.x) ^ 2 + (a.entrance.y - here.y) ^ 2) or 0
      local db = here and ((b.entrance.x - here.x) ^ 2 + (b.entrance.y - here.y) ^ 2) or 0
      return da < db
    end)
    local items = {}
    for i, p in ipairs(all) do
      items[#items + 1] = { label = p.label, rightLabel = p.owner and p.owner or (fmt(p.price) .. " $"), value = i, description = p.id .. " · " .. p.interiorLabel }
    end
    local index = RLX.OpenMenu(source, { title = T("admin_list", #all), items = items })
    local p = index and all[index]
    if p then edit(source, x, p) end
  end
end)

---------------------------------------------------------------------------

lsmp.createThread(function()
  for _, def in ipairs(PropertyList or {}) do
    local ok, err = RLX.AddProperty(def)
    if not ok then lsmp.warn("[rlx_properties] " .. tostring(def.id) .. ": " .. tostring(err)) end
  end
  refreshAll()
end)
