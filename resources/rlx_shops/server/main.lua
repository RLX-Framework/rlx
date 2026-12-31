-- RLX Shops: the shops of shared/config.lua, on the RLX shop API.
-- Each shop is registered once (RLX.RegisterShop): prices and items are
-- checked by the core. A counter = an interaction point; E opens the shop
-- (RLX.OpenShop: the list, the quantity, the payment).
--
-- Settings from LSAdmin (Resources > rlx_shops > Config), applied at once:
--   ShopsConfig.maxPerPurchase   20
--   Shops.superette.items        [{"name":"bread","price":4},{"name":"water","price":2}]
--   Shops.superette.label        Corner shop
--   Shops.mystore                {"label":"My store","items":[...],"coords":[{"x":0,"y":0,"z":0}]}

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  registry = "Adds its shops.",
})

local T = RLX.Translator(Locales)

local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end

-- Several shops can share one list in the config file: each gets its own,
-- so a setting changes one shop only.
for _, shop in ipairs(Shops) do
  shop.items, shop.coords = copy(shop.items), copy(shop.coords)
end

local placed = { shops = {}, points = {} }

local function removeAll()
  for _, id in ipairs(placed.points) do
    RLX.RemovePoint(id)
    RLX.RemoveBlip(id)
  end
  for _, id in ipairs(placed.shops) do RLX.RemoveShop(id) end
  placed = { shops = {}, points = {} }
end

local function placeAll()
  for _, shop in ipairs(Shops) do
    if type(shop.id) ~= "string" or type(shop.coords) ~= "table" or #shop.coords == 0 then
      lsmp.warn("[rlx_shops] a shop needs an id and coords: " .. tostring(shop.id))
    else
      local ok, err = RLX.RegisterShop(shop.id, {
        label = shop.label, mode = shop.mode, items = shop.items, accounts = shop.accounts or ShopsConfig.payment,
        society = shop.society, job = shop.job, license = shop.license, maxPerPurchase = ShopsConfig.maxPerPurchase,
      })
      if ok then placed.shops[#placed.shops + 1] = shop.id else lsmp.warn("[rlx_shops] " .. shop.id .. ": " .. tostring(err)) end
      for i, c in ipairs(shop.coords) do
        local id = shop.id .. "_" .. i
        local shopId, label = shop.id, shop.label or shop.id
        RLX.AddPoint({
          id = id, coords = c, radius = 1.6, text = T("open", label), job = shop.job,
          marker = { type = 29, size = { x = 0.55, y = 0.55, z = 0.55 }, color = { r = 47, g = 191, b = 113, a = 150 }, rotate = true, offsetZ = 0.2 },
        }, function(source, action)
          if action == "press" then RLX.OpenShop(source, shopId) end
        end)
        placed.points[#placed.points + 1] = id
        if shop.blip then
          RLX.AddBlip({ id = id, coords = c, sprite = shop.blip.sprite, color = shop.blip.color, scale = 0.75, label = label, job = shop.job })
        end
      end
    end
  end
end

-- A setting changed in LSAdmin: the shops are placed again.
RLX.UseConfig({ Shops = Shops, ShopsConfig = ShopsConfig }, function()
  removeAll()
  placeAll()
end)
placeAll()

-- Other resources hear about purchases (kept from older versions).
RLX.On("shopBought", function(source, shop, item, count, total, account)
  lsmp.emit("rlx_shops:bought", source, shop, item, count, total, account)
end)
