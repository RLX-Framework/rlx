-- RLX Clothe Shop (server): shops (clothes, barber, masks) and
-- wardrobe (saved outfits, the character's "outfits" metadata).

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  money = "Clothes are paid.",
  characters = "Changes the clothes and keeps the outfits.",
})

local T = RLX.Translator(Locales)

local function copy(v)
  if type(v) ~= "table" then return v end
  local o = {}
  for k, x in pairs(v) do o[k] = copy(x) end
  return o
end

local function same(x, y)
  if type(x) ~= "table" or type(y) ~= "table" then return x == y end
  for k, v in pairs(x) do if not same(v, y[k]) then return false end end
  for k in pairs(y) do if x[k] == nil then return false end end
  return true
end

-- A piece: its collection and its place in it when both know them (skins saved
-- long ago only have the overall number), and the variant.
local function samePiece(x, y)
  if type(x) ~= "table" or type(y) ~= "table" then return x == y end
  if x.d == nil or y.d == nil then return same(x, y) end
  if (x.t or 0) ~= (y.t or 0) then return false end
  if x.c ~= nil and y.c ~= nil and x.l ~= nil and y.l ~= nil then return x.c == y.c and x.l == y.l end
  return x.d == y.d
end

-- How many things changed between two appearances: each piece of clothing,
-- accessory or overlay counts once, whatever changed on it (model, variant);
-- the haircut and its colour count one each.
local function changes(a, b)
  local n = 0
  for _, part in ipairs({ "components", "props", "overlays" }) do
    local x, y = a[part] or {}, b[part] or {}
    for k, v in pairs(x) do if not samePiece(v, y[k]) then n = n + 1 end end
    for k in pairs(y) do if x[k] == nil then n = n + 1 end end
  end
  local h, i = a.hair or {}, b.hair or {}
  if not samePiece({ d = h.style, t = h.texture, c = h.c, l = h.l }, { d = i.style, t = i.texture, c = i.c, l = i.l }) then n = n + 1 end
  if h.color ~= i.color or h.highlight ~= i.highlight then n = n + 1 end
  for _, part in ipairs({ "face", "headBlend", "eyeColor" }) do
    if not same(a[part], b[part]) then n = n + 1 end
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
