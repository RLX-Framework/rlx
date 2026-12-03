-- RLX Shops: the shops of shared/config.lua, on the RLX shop API.
-- Each shop is registered once (RLX.RegisterShop): prices and items are
-- checked by the core. A counter = an interaction point; E opens the shop
-- (RLX.OpenShop: the list, the quantity, the payment).

local T = RLX.Translator(Locales)

for _, shop in ipairs(Shops) do
  local ok, err = RLX.RegisterShop(shop.id, {
    label = shop.label, mode = shop.mode, items = shop.items, accounts = shop.accounts or ShopsConfig.payment,
    society = shop.society, job = shop.job, license = shop.license, maxPerPurchase = ShopsConfig.maxPerPurchase,
  })
  if not ok then lsmp.warn("[rlx_shops] " .. shop.id .. ": " .. tostring(err)) end
  for i, c in ipairs(shop.coords) do
    local id = shop.id .. "_" .. i
    RLX.AddPoint({
      id = id, coords = c, radius = 1.6, text = T("open", shop.label), job = shop.job,
      marker = { type = 29, size = { x = 0.55, y = 0.55, z = 0.55 }, color = { r = 47, g = 191, b = 113, a = 150 }, rotate = true, offsetZ = 0.2 },
    }, function(source, action)
      if action == "press" then RLX.OpenShop(source, shop.id) end
    end)
    if shop.blip then
      RLX.AddBlip({ id = id, coords = c, sprite = shop.blip.sprite, color = shop.blip.color, scale = 0.75, label = shop.label, job = shop.job })
    end
  end
end

-- Other resources hear about purchases (kept from older versions).
RLX.On("shopBought", function(source, shop, item, count, total, account)
  lsmp.emit("rlx_shops:bought", source, shop, item, count, total, account)
end)
