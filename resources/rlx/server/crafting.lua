-- RLX (server): crafting. Recipes turn items (and money) into other items, at a
-- bench, anywhere, or from your own script. The server checks and swaps
-- everything at once: nothing is lost if the result does not fit.
--
--   RLX.AddRecipe({
--     id = "lockpick", label = "Lockpick", category = "Tools",
--     result = { item = "lockpick", count = 1, metadata = nil },
--     ingredients = { scrap_metal = 2, tape = 1 },     -- consumed
--     tools = { "screwdriver" },                       -- needed, kept
--     money = { money = 50 },                          -- account = amount, paid
--     duration = 4000, anim = { dict, clip } | scenario = "PROP_HUMAN_BUM_BIN",
--     prop = { model, bone, offset, rotation },
--     skillCheck = { "easy", "medium" },               -- failed: nothing happens (loseOnFail: ingredients lost)
--     job = "mechanic" | { mechanic = 2 }, bench = "workshop" | { "a", "b" } (nil: every bench),
--     maxCount = 10,                                   -- craft several at once (asked)
--   })
--   RLX.AddCraftingBench({ id = "workshop", label = "Workbench", coords, radius = 1.5,
--     job = nil, recipes = nil (ids, nil: all for this bench), blip = { sprite, color } })
--   RLX.OpenCrafting(source, benchId | nil)     -- the menu (from an item, a target, a key...)
--   RLX.Craft(source, recipeId, count)          -- no interface: check and swap at once
--   RLX.CanCraft(source, recipeId, count)       -- ok, reason, missing
--   RLX.GetRecipes(benchId)  RLX.RemoveRecipe(id)  RLX.RemoveCraftingBench(id)
-- Hook "craft" { source, recipe, count, bench } (cancel / modify count).
-- Event rlx:crafted (source, recipeId, count, bench).

Crafting = { recipes = {}, benches = {} }

local function notify(src, text, kind) lsmp.emitClient(src, "rlx:notify", tostring(text or ""), kind or "info") end
-- An interface on the player's screen (menu, input, progress, skillcheck): waits.
local function ask(src, kind, opts)
  local res, err = lsmp.callClient(src, { name = "rlx:ui", timeoutMs = 300000 }, kind, opts)
  if err or res == lsmp.null then return nil end
  return res
end

local function itemLabel(name)
  local d = Registry.items[name]
  return d and d.label or tostring(name)
end

local function access(v)
  if type(v) == "string" then return { [v] = 0 } end
  if type(v) ~= "table" then return nil end
  local out = {}
  for k, x in pairs(v) do
    if type(k) == "string" then out[k] = Util.toInt(x) or 0 elseif type(x) == "string" then out[x] = 0 end
  end
  return next(out) and out or nil
end

local function list(v)
  if type(v) == "string" then return { v } end
  if type(v) ~= "table" then return nil end
  local out = {}
  for _, x in ipairs(v) do out[#out + 1] = tostring(x) end
  return #out > 0 and out or nil
end

function Crafting.addRecipe(def, owner)
  if type(def) ~= "table" or def.id == nil then return nil, "recipe with an id expected" end
  local res = type(def.result) == "table" and def.result or { item = def.result }
  if type(res.item) ~= "string" or not Registry.items[res.item] then return nil, "result: unknown item " .. tostring(res.item) end
  local ingredients = {}
  for name, n in pairs(type(def.ingredients) == "table" and def.ingredients or {}) do
    if type(name) == "string" then
      if not Registry.items[name] then return nil, "unknown ingredient: " .. name end
      ingredients[name] = math.max(1, Util.toInt(n) or 1)
    end
  end
  local money = {}
  for acc, n in pairs(type(def.money) == "table" and def.money or {}) do
    if type(acc) == "string" and (Util.toInt(n) or 0) > 0 then money[acc] = Util.toInt(n) end
  end
  local r = {
    id = tostring(def.id), owner = owner, label = tostring(def.label or itemLabel(res.item)):sub(1, 64),
    category = def.category and tostring(def.category):sub(1, 40) or nil,
    description = def.description and tostring(def.description):sub(1, 160) or nil,
    result = { item = res.item, count = math.max(1, Util.toInt(res.count) or 1), metadata = type(res.metadata) == "table" and res.metadata or nil },
    ingredients = ingredients, tools = list(def.tools), money = money,
    duration = Util.clamp(Util.toInt(def.duration) or 3000, 0, 600000),
    anim = type(def.anim) == "table" and def.anim or nil, scenario = type(def.scenario) == "string" and def.scenario or nil,
    prop = type(def.prop) == "table" and def.prop or nil,
    skillCheck = def.skillCheck, loseOnFail = def.loseOnFail == true,
    job = access(def.job), benches = list(def.bench),
    maxCount = Util.clamp(Util.toInt(def.maxCount) or 1, 1, 100),
  }
  Crafting.recipes[r.id] = r
  return r.id
end

function Crafting.removeRecipe(id) local had = Crafting.recipes[tostring(id)] ~= nil; Crafting.recipes[tostring(id)] = nil; return had end

local function benchPointId(id) return "craft:" .. id end

function Crafting.addBench(def, owner)
  if type(def) ~= "table" or def.id == nil then return nil, "bench with an id expected" end
  local c = Util.vec(def.coords)
  local b = { id = tostring(def.id), owner = owner, label = tostring(def.label or L("craft_bench")):sub(1, 64), coords = c,
    radius = Util.clamp(Util.toNumber(def.radius) or 1.5, 0.5, 10.0), job = access(def.job), recipes = list(def.recipes) }
  Crafting.benches[b.id] = b
  Crafting.listenPoint(b.id)
  if c and def.point ~= false then
    local jobs
    if b.job then jobs = {}; for j in pairs(b.job) do jobs[#jobs + 1] = j end end
    Points.add({ id = benchPointId(b.id), coords = c, radius = b.radius, text = "[E] " .. b.label, job = jobs,
      marker = def.marker }, "rlx")
    if type(def.blip) == "table" then
      Points.addBlip({ id = benchPointId(b.id), coords = c, sprite = def.blip.sprite or 566, color = def.blip.color or 47, label = b.label, job = jobs }, "rlx")
    end
  end
  return b.id
end

function Crafting.removeBench(id)
  id = tostring(id)
  if not Crafting.benches[id] then return false end
  Crafting.benches[id] = nil
  Points.remove(benchPointId(id))
  pcall(Points.removeBlip, benchPointId(id))
  return true
end

local function jobOk(P, acc)
  if not acc then return true end
  return acc[P.job] ~= nil and (P.jobGrade or 0) >= acc[P.job]
end

local function forBench(r, benchId)
  local b = benchId and Crafting.benches[benchId]
  if b and b.recipes then
    local found = false
    for _, id in ipairs(b.recipes) do if id == r.id then found = true; break end end
    if not found then return false end
  end
  if not r.benches then return true end
  if not benchId then return false end
  for _, id in ipairs(r.benches) do if id == benchId then return true end end
  return false
end

function Crafting.recipesFor(benchId, P)
  local out = {}
  for _, r in pairs(Crafting.recipes) do
    if forBench(r, benchId) and (not P or jobOk(P, r.job)) then out[#out + 1] = r end
  end
  table.sort(out, function(a, b)
    if (a.category or "") ~= (b.category or "") then return (a.category or "") < (b.category or "") end
    return a.label < b.label
  end)
  return out
end

-- ok, reason, missing ({ { label, have, need } })
function Crafting.check(src, r, count)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("refused") end
  if P:isDead() then return false, E("job_action_denied") end
  if not jobOk(P, r.job) then return false, E("job_action_denied") end
  count = Util.clamp(Util.toInt(count) or 1, 1, r.maxCount)
  local missing = {}
  for name, n in pairs(r.ingredients) do
    local have, need = P:getItemCount(name), n * count
    if have < need then missing[#missing + 1] = { label = itemLabel(name), have = have, need = need } end
  end
  for _, name in ipairs(r.tools or {}) do
    if P:getItemCount(name) < 1 then missing[#missing + 1] = { label = itemLabel(name), have = 0, need = 1 } end
  end
  for acc, n in pairs(r.money) do
    local have, need = P:getAccountMoney(acc) or 0, n * count
    if have < need then missing[#missing + 1] = { label = acc, have = have, need = need } end
  end
  if #missing > 0 then return false, E("craft_missing"), missing end
  return true
end

-- Check and swap at once; on failure, nothing has changed.
function Crafting.craft(src, id, count, benchId)
  local r = Crafting.recipes[tostring(id)]
  if not r then return false, E("craft_unknown") end
  local P = Players[Util.toInt(src) or -1]
  count = Util.clamp(Util.toInt(count) or 1, 1, r.maxCount)
  local data, why = Hooks.run("craft", { source = src, recipe = r.id, count = count, bench = benchId }, { "recipe", "bench" })
  if not data then return false, why or E("refused") end
  count = Util.clamp(Util.toInt(data.count) or count, 1, r.maxCount)
  local ok, reason = Crafting.check(src, r, count)
  if not ok then return false, reason end
  local taken = {}
  local function undo()
    for _, t in ipairs(taken) do
      if t.item then P:addItem(t.item, t.count) else P:addAccountMoney(t.account, t.count, "craft:undo") end
    end
  end
  for name, n in pairs(r.ingredients) do
    if not P:removeItem(name, n * count) then undo(); return false, E("craft_missing") end
    taken[#taken + 1] = { item = name, count = n * count }
  end
  for acc, n in pairs(r.money) do
    if not P:removeAccountMoney(acc, n * count, "craft:" .. r.id) then undo(); return false, E("craft_missing") end
    taken[#taken + 1] = { account = acc, count = n * count }
  end
  local added, err = P:addItem(r.result.item, r.result.count * count, r.result.metadata)
  if not added then undo(); return false, err or E("inventory_full") end
  lsmp.emit("rlx:crafted", src, r.id, count, benchId)
  pcall(Logs.write, "items", "Craft", ("%s crafted %dx %s"):format(P:getName(), count, r.id))
  return true
end

-- The interface: the menu of the bench, how many, the progress bar, the skill check.
local busy = {}
function Crafting.open(src, benchId)
  src = Util.toInt(src)
  local P = src and Players[src]
  if not P or busy[src] then return false end
  local b = benchId and Crafting.benches[tostring(benchId)]
  if benchId and not b then return false, E("craft_unknown") end
  if b and not jobOk(P, b.job) then return false, E("job_action_denied") end
  local recipes = Crafting.recipesFor(b and b.id, P)
  if #recipes == 0 then notify(src, L("craft_nothing"), "info"); return false end
  busy[src] = true
  local ok, err = pcall(function()
    local items = {}
    for _, r in ipairs(recipes) do
      local parts = {}
      for name, n in pairs(r.ingredients) do parts[#parts + 1] = ("%dx %s (%d)"):format(n, itemLabel(name), P:getItemCount(name)) end
      for _, name in ipairs(r.tools or {}) do parts[#parts + 1] = itemLabel(name) .. " " .. L("craft_tool") end
      for acc, n in pairs(r.money) do parts[#parts + 1] = ("%d %s"):format(n, acc) end
      table.sort(parts)
      local can = Crafting.check(src, r, 1)
      items[#items + 1] = { label = r.label, value = r.id, rightLabel = r.result.count > 1 and ("x" .. r.result.count) or nil,
        description = (r.description and (r.description .. " · ") or "") .. table.concat(parts, " · "), disabled = not can }
    end
    local choice = ask(src, "menu", { title = b and b.label or L("craft_title"), subtitle = L("craft_subtitle"), items = items })
    local r = choice and Crafting.recipes[tostring(choice)]
    if not r then return end
    local count = 1
    if r.maxCount > 1 then
      local res = ask(src, "input", { title = r.label, fields = { { name = "count", label = L("craft_count"), type = "number", min = 1, max = r.maxCount, default = 1 } } })
      count = res and Util.clamp(Util.toInt(res.count) or 0, 0, r.maxCount) or 0
      if count < 1 then return end
    end
    local can, why = Crafting.check(src, r, count)
    if not can then notify(src, why, "error"); return end
    if r.duration > 0 then
      local done = ask(src, "progress", { label = r.label, duration = r.duration * math.min(count, 5) // 1, anim = r.anim, scenario = r.scenario, prop = r.prop })
      if done ~= true then return end
    end
    if r.skillCheck then
      local passed = ask(src, "skillcheck", { difficulty = r.skillCheck })
      if passed ~= true then
        if r.loseOnFail then for name, n in pairs(r.ingredients) do P:removeItem(name, n * count) end end
        notify(src, L("craft_failed"), "error")
        return
      end
    end
    -- Still at the bench?
    if b and b.coords then
      local ped = lsmp.getPlayerPed(src)
      local here = ped and lsmp.getEntityCoords(ped)
      if not here or Util.distance(here, b.coords) > b.radius + 3.0 then notify(src, L("stash_too_far"), "error"); return end
    end
    local done, why2 = Crafting.craft(src, r.id, count, b and b.id)
    notify(src, done and L("craft_done", r.label, r.result.count * count) or why2, done and "success" or "error")
  end)
  busy[src] = nil
  if not ok then lsmp.warn("[RLX] crafting: " .. tostring(err)) end
  return true
end

-- Bench points: "[E] Workbench" opens its menu.
local pointHandlers = {}
function Crafting.listenPoint(id)
  if pointHandlers[id] then return end
  pointHandlers[id] = true
  lsmp.on("rlx:point:rlx:" .. benchPointId(id), function(src, action)
    if action == "press" and Crafting.benches[id] then lsmp.createThread(function() Crafting.open(src, id) end) end
  end)
end

function Crafting.unregisterResource(resource)
  for id, r in pairs(Crafting.recipes) do if r.owner == resource then Crafting.recipes[id] = nil end end
  for id, b in pairs(Crafting.benches) do if b.owner == resource then Crafting.removeBench(id) end end
end

lsmp.on("playerLeave", function(src) busy[src] = nil end)
