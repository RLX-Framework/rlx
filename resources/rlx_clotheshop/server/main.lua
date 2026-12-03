-- RLX Clothe Shop (server): shops (clothes, barber, masks) and
-- wardrobe (saved outfits, the character's "outfits" metadata).

local T = RLX.Translator(Locales)

local function copy(v)
  if type(v) ~= "table" then return v end
  local o = {}
  for k, x in pairs(v) do o[k] = copy(x) end
  return o
end

-- How many elements changed between two appearances (across all parts).
local function changes(a, b)
  local n = 0
  local function walk(x, y)
    if type(x) ~= "table" or type(y) ~= "table" then
      if x ~= y then n = n + 1 end
      return
    end
    local seen = {}
    for k, v in pairs(x) do seen[k] = true; walk(v, y[k]) end
    for k, v in pairs(y) do if not seen[k] then walk(nil, v) end end
  end
  for _, part in ipairs({ "components", "props", "hair", "overlays", "face", "eyes", "heritage" }) do
    if a[part] ~= nil or b[part] ~= nil then
      local before = n
      walk(a[part], b[part])
      -- A piece of clothing = drawable + texture: counted once per piece.
      if part == "components" or part == "props" then n = before + math.ceil((n - before) / 2) end
    end
  end
  return n
end

local function pay(x, amount)
  for _, acc in ipairs(ClotheConfig.payment) do
    if x.getAccountMoney(acc) >= amount and x.removeAccountMoney(acc, amount, "clotheshop") then return true end
  end
  return false
end

local function shopping(source, shop)
  local x = RLX.GetPlayer(source)
  if not x then return end
  local before = x.getSkin()
  local after = RLX.OpenSkinMenu(source, { categories = shop.categories })
  if not after then return end -- cancelled: the editor put the old appearance back
  local n = changes(before or {}, after)
  if n == 0 then return x.showNotification(T("no_change"), "info") end
  local price = n * shop.pricePerItem
  if not pay(x, price) then
    x.setSkin(before)
    RLX.ApplySkin(source)
    return x.showNotification(T("no_money", price), "error")
  end
  x.showNotification(T("paid", price), "success")
  lsmp.emit("rlx_clotheshop:bought", source, shop.id, price)
end

---------------------------------------------------------------------------
-- Wardrobe
---------------------------------------------------------------------------

local function outfits(x)
  local o = x.getMeta("outfits")
  return type(o) == "table" and o or {}
end

local function wardrobe(source)
  while true do
    local x = RLX.GetPlayer(source)
    if not x then return end
    local list = outfits(x)
    local items = {}
    for i, o in ipairs(list) do items[#items + 1] = { label = o.name, value = "wear:" .. i } end
    if #items == 0 then items[#items + 1] = { label = T("none"), disabled = true } end
    items[#items + 1] = { label = T("save"), value = "save" }
    for i, o in ipairs(list) do items[#items + 1] = { label = T("delete", o.name), value = "del:" .. i } end
    local choice = RLX.OpenMenu(source, { title = T("outfits"), items = items })
    if not choice then return end
    x = RLX.GetPlayer(source)
    if not x then return end
    list = outfits(x)
    if choice == "save" then
      if #list >= ClotheConfig.maxOutfits then
        x.showNotification(T("too_many", ClotheConfig.maxOutfits), "error")
      else
        local a = RLX.Input(source, { title = T("save"), fields = { { name = "name", label = T("outfit_name"), type = "text", maxLength = 24, required = true } } })
        local name = a and tostring(a.name or ""):sub(1, 24)
        if name and name ~= "" then
          local skin = x.getSkin() or {}
          list[#list + 1] = { name = name, components = copy(skin.components), props = copy(skin.props) }
          x.setMeta("outfits", list)
          x.showNotification(T("saved", name), "success")
        end
      end
    else
      local what, i = choice:match("^(%a+):(%d+)$")
      local o = list[tonumber(i or 0)]
      if o and what == "wear" then
        local skin = x.getSkin() or {}
        skin.components, skin.props = copy(o.components), copy(o.props)
        x.setSkin(skin)
        RLX.ApplySkin(source)
        return
      elseif o and what == "del" then
        table.remove(list, tonumber(i))
        x.setMeta("outfits", list)
        x.showNotification(T("deleted"), "success")
      end
    end
  end
end

local function open(source, shop)
  if not shop.wardrobe then return shopping(source, shop) end
  local choice = RLX.OpenMenu(source, { title = shop.label, items = {
    { label = T("change"), value = "shop" }, { label = T("outfits"), value = "wardrobe" },
  } })
  if choice == "shop" then shopping(source, shop) elseif choice == "wardrobe" then wardrobe(source) end
end

for _, shop in ipairs(ClotheShops) do
  for i, c in ipairs(shop.coords) do
    local id = "clothe_" .. shop.id .. "_" .. i
    RLX.AddPoint({
      id = id, coords = c, radius = 1.8, text = T("open", shop.label),
      marker = { type = 27, size = { x = 1.2, y = 1.2, z = 0.6 }, color = { r = 61, g = 139, b = 255, a = 120 } },
    }, function(source, action) if action == "press" then open(source, shop) end end)
    if shop.blip then RLX.AddBlip({ id = id, coords = c, sprite = shop.blip.sprite, color = shop.blip.color, scale = 0.7, label = shop.label }) end
  end
end

-- Another resource opens the wardrobe (a home, a locker room):
-- lsmp.call("rlx_clotheshop:wardrobe", source). Server resources only.
lsmp.onCall("rlx_clotheshop:wardrobe", function(caller, source)
  if caller ~= nil then return nil end
  wardrobe(math.tointeger(source))
  return true
end)

-- /outfits: the wardrobe, anywhere (disable it to keep it for shops and homes).
for _, name in ipairs({ "outfits" }) do RLX.RegisterCommand(name, { help = T("outfits_help"), permission = false, console = false }, function(ctx)
  wardrobe(ctx.source)
end) end
