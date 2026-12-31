-- RLX Vehicle Shop : concessions (shared/config.lua).
-- The salesman = an RLX point: categories, models, payment, then the
-- vehicle becomes an RLX owned vehicle (RLX.AddVehicle) and comes out on
-- the dealership spot. Everything is checked here, on the server.
--
-- Hook for other resources: "vehicleshop:buy"
--   { source, shop, model, price, account } : annuler (return false, raison)
--   or change the price (d.price = ...; return d).
-- Event: "rlx_vehicleshop:bought" (source, plate, model, price, shopId).

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Vehicles are paid.",
  societies = "The dealership cashes the sales.",
  vehicles = "Delivers the vehicle.",
})

local T = RLX.Translator(Locales)

local function fmt(n)
  local s = tostring(math.tointeger(n) or n)
  return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

local function accountLabels()
  local labels = {}
  for _, a in ipairs(RLX.GetAccounts() or {}) do labels[a.name] = a.label end
  return labels
end

local function buy(source, shop, entry, account)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  if VehicleShopConfig.license and not xPlayer.hasLicense(VehicleShopConfig.license) then
    return xPlayer.showNotification(T("no_license"), "error")
  end
  local data, why = RLX.RunHook("vehicleshop:buy", { source = source, shop = shop.id, model = entry.model, price = entry.price, account = account })
  if not data then return xPlayer.showNotification(T("failed", why or "?"), "error") end
  local price = math.tointeger(tonumber(data.price)) or entry.price
  if price < 0 then return end
  -- A company without an account gets nothing, and does not block the sale.
  local society = shop.society and RLX.GetSocietyMoney(shop.society) ~= nil and shop.society or nil
  -- The payment, the vehicle and the company's money: all of it, or nothing.
  local ok, info = RLX.Transaction(function(tx)
    if price > 0 then tx.removeAccountMoney(source, account, price, "vehicleshop:" .. entry.model) end
    tx.addVehicle(xPlayer.citizenid, entry.model, { garage = shop.garage })
    if society and price > 0 then tx.addSocietyMoney(society, price, "vehicleshop:" .. entry.model) end
  end)
  if not ok then
    local poor = RLX.GetLastError() == "not_enough_money"
    return xPlayer.showNotification(poor and T("no_money") or T("failed", info or "?"), "error")
  end
  local plate = info.plate
  RLX.Log("vehicleshop", T("log_bought"), ("%s [%s]: %s (%s) for %d $"):format(xPlayer.name, xPlayer.citizenid, entry.model, plate, price), "info")
  lsmp.emit("rlx_vehicleshop:bought", source, plate, entry.model, price, shop.id)
  -- On the dealership spot, or in the garage if it is taken.
  local netId = nil
  for _, spot in ipairs(shop.spawns or { shop.spawn }) do
    if RLX.IsSpotFree({ x = spot.x, y = spot.y, z = spot.z }, 3.0) then
      netId = RLX.SpawnOwnedVehicle(plate, spot, { owner = source, warp = true, heading = spot.heading })
      if netId then break end
    end
  end
  if netId then
    xPlayer.showNotification(T("bought", entry.label, plate), "success")
  else
    xPlayer.showNotification(T("delivered", entry.label, plate), "success")
  end
end

local function open(source, shop)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer then return end
  while true do
    local cats = {}
    for _, c in ipairs(shop.categories) do
      local n = 0
      for _, e in ipairs(Catalog) do if e.category == c then n = n + 1 end end
      if n > 0 then cats[#cats + 1] = { label = Categories[c] or c, rightLabel = tostring(n), value = c } end
    end
    local cat = RLX.OpenMenu(source, { title = shop.label, subtitle = T("category"), items = cats })
    if not cat then return end
    local items, list = {}, {}
    for _, e in ipairs(Catalog) do
      if e.category == cat then
        list[#list + 1] = e
        items[#items + 1] = { label = e.label, rightLabel = fmt(e.price) .. " $", value = #list }
      end
    end
    local index = RLX.OpenMenu(source, { title = Categories[cat] or cat, subtitle = shop.label, items = items })
    local entry = index and list[index]
    if entry then
      local labels = accountLabels()
      local options = {}
      for _, acc in ipairs(VehicleShopConfig.payment) do options[#options + 1] = { label = labels[acc] or acc, value = acc } end
      local answer = RLX.Input(source, {
        title = entry.label, submit = T("buy"),
        fields = { { name = "account", label = T("payment"), type = "select", options = options } },
      })
      if answer then
        local allowed = false
        for _, acc in ipairs(VehicleShopConfig.payment) do if acc == answer.account then allowed = true end end
        if allowed and RLX.Confirm(source, { title = T("confirm_title"), text = T("confirm_text", entry.label, fmt(entry.price)) }) then
          return buy(source, shop, entry, answer.account)
        end
      end
    end
  end
end

for _, shop in ipairs(VehicleShops) do
  RLX.AddPoint({
    id = "vehicleshop_" .. shop.id, coords = shop.point, radius = 1.6, text = T("open"),
    marker = { type = 36, size = { x = 0.8, y = 0.8, z = 0.8 }, color = { r = 47, g = 191, b = 113, a = 160 }, rotate = true, offsetZ = 0.0 },
  }, function(source, action) if action == "press" then open(source, shop) end end)
  if shop.blip then
    RLX.AddBlip({ id = "vehicleshop_" .. shop.id, coords = shop.point, sprite = shop.blip.sprite, color = shop.blip.color, scale = 0.8, label = shop.label })
  end
end
