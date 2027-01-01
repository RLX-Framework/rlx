-- RLX: several changes, all or nothing.
--
--   local ok, why = RLX.Transaction(function(tx)
--     tx.removeAccountMoney(source, "bank", 25000, "garage")
--     tx.addVehicle(citizenid, "sultan")
--     tx.addSocietyMoney("garage", 25000, "sale")
--   end)
--
-- Either everything is done, or nothing is, and the reason says what refused
-- (hooks included). What is done is saved in one piece (server/store.lua):
-- a crash never keeps one half. Items moved in a transaction keep their identity.
--
-- In order: what must wait (a stash to load, a character out of the game...) is
-- prepared; the steps run in one go, without waiting; the steps that live in the
-- database only (vehicles, tx.query) are written with everything else, and if the
-- database refuses, the steps already done are put back.
--
-- who: a player (source) or a citizenid. A character out of the game gives and receives
-- money and items too (server/offline.lua): their save changes with the rest.

Transact = { steps = {}, nextId = 0 }
local S = Transact.steps -- people: the arguments of a step up to this one name who is concerned

---------------------------------------------------------------------------
-- Who is concerned
---------------------------------------------------------------------------

local function wanted(ctx, who)
  if math.type(who) == "float" then who = Util.toInt(who) end
  if math.type(who) == "integer" then
    local P = Players[who]
    if not P then return false, E("cmd_not_loaded") end
    ctx.who[who] = { P = P }
    return true
  end
  if type(who) ~= "string" or who == "" then return false, "player or citizenid expected" end
  if ctx.who[who] then return true end
  local src = PlayerByCitizen[who]
  if src and Players[src] then ctx.who[who] = { P = Players[src] }; return true end
  local c, err = Offline.getCharacter(who)
  if not c then return false, err or E("char_not_found") end
  local w = { cid = who, charId = c.charId }
  ctx.who[who] = w
  ctx.offline[#ctx.offline + 1] = w
  return true
end

-- The xPlayer (or the offline character) of a step, checked again at the last moment.
local function get(ctx, who)
  if math.type(who) == "float" then who = Util.toInt(who) end
  local w = ctx.who[who]
  if not w then return nil, "player or citizenid expected" end
  if w.P and w.P.detached then return nil, "player left" end
  return w
end

---------------------------------------------------------------------------
-- Putting back
---------------------------------------------------------------------------

local function hand() return Identity.moving[coroutine.running() or "main"] or {} end

-- Runs a removal; putting back gives exactly the stacks that left.
local function removing(ctx, fn, back)
  local h = hand()
  local first = #h
  local ok, err = fn()
  if not ok then return false, err end
  local gone = {}
  for i = first + 1, #h do gone[#gone + 1] = { name = h[i].name, count = h[i].count, md = h[i].metadata } end
  ctx.undo[#ctx.undo + 1] = function() for _, g in ipairs(gone) do back(g.name, g.count, g.md) end end
  return true, gone
end

local takeFrom = Inventory.takeFrom

---------------------------------------------------------------------------
-- Money
---------------------------------------------------------------------------

-- cash: the xPlayer method without an account (addMoney, removeMoney), which a resource may have
-- overridden: the same thing happens here as outside a transaction.
local function money(method, sign, cash)
  return {
    right = "money", people = 2,
    prepare = function(ctx, who, account, amount)
      if not Registry.accounts[account] then return false, E("cmd_bad_account", tostring(account)) end
      return wanted(ctx, who)
    end,
    apply = function(ctx, who, account, amount, reason)
      amount = Util.toInt(amount)
      if not amount or amount < 0 then return false, E("invalid_amount") end
      local w, err = get(ctx, who)
      if not w then return false, err end
      local P = w.P
      if not P then
        local new, why
        local done = removing(ctx, function() new, why = w.absent:changeMoney(account, sign * amount); return new ~= nil, why end,
          function(n, c, md) Inventory.giveBack(w.absent, n, c, md) end)
        if not done then return false, why end
        ctx.after[#ctx.after + 1] = function()
          lsmp.emit("rlx:offlineMoneyChanged", w.cid, account, new, sign * amount, reason and tostring(reason) or "unknown")
        end
        return true
      end
      local before = P:getAccountMoney(account)
      local ok, why
      if cash then ok, why = P[cash](P, amount, reason) else ok, why = P[method](P, account, amount, reason) end
      if not ok then return false, why end
      local delta = P:getAccountMoney(account) - before
      if delta ~= 0 then
        ctx.undo[#ctx.undo + 1] = function()
          if delta < 0 then return Inventory.giveBack(P, account, -delta, nil, "undo") end
          local item = Player.moneyItem(account)
          if item then
            takeFrom(P.inventory, item, delta, nil, P.citizenid)
            P:inventoryChanged()
          else
            Inventory.giveBack(P, account, -delta, nil, "undo")
          end
        end
      end
      return true
    end,
  }
end
S.addAccountMoney = money("addAccountMoney", 1)
S.removeAccountMoney = money("removeAccountMoney", -1)

-- Cash.
local function cash(def)
  return {
    right = "money", people = 2,
    prepare = function(ctx, who) return def.prepare(ctx, who, "money") end,
    apply = function(ctx, who, amount, reason) return def.apply(ctx, who, "money", amount, reason) end,
  }
end
S.addMoney = cash(money("addAccountMoney", 1, "addMoney"))
S.removeMoney = cash(money("removeAccountMoney", -1, "removeMoney"))

local function society(method, sign)
  return {
    right = "societies",
    apply = function(ctx, name, amount, reason)
      local before = Societies.getMoney(name)
      local ok, err = Societies[method](name, amount, reason)
      if not ok then return false, err end
      local delta = Societies.getMoney(name) - before
      ctx.undo[#ctx.undo + 1] = function() Societies.shift(name, -delta, "undo") end
      return true
    end,
  }
end
S.addSocietyMoney = society("addMoney")
S.removeSocietyMoney = society("removeMoney")

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

local function stashOf(v) return type(v) == "string" and v:match("^stash:(.+)$") or nil end

local function reach(ctx, place)
  local id = stashOf(place)
  if not id then return wanted(ctx, place) end
  if not Stashes.def(id) then return false, E("stash_unknown") end
  local d, err = Stashes.load(id)
  if not d then return false, err end
  return true
end

-- Said once it is saved: what a character out of the game received (or gave: n < 0).
local function later(ctx, cid, name, n, md)
  ctx.after[#ctx.after + 1] = function() lsmp.emit("rlx:offlineItemsChanged", cid, name, n, md) end
end

local function add(ctx, place, name, count, md)
  local id = stashOf(place)
  if id then
    local ok, err = Stashes.add(id, name, count, md)
    if not ok then return false, err end
    count = Util.toInt(count) or 1
    ctx.undo[#ctx.undo + 1] = function()
      local d = Stashes.data[id]
      if d then takeFrom(d.items, name, count, md, "stash:" .. id); Stashes.changed(id) end
    end
    return true
  end
  local w, why = get(ctx, place)
  if not w then return false, why end
  local P = w.P or w.absent
  local before = P:getItemCount(name)
  local ok, err, real = P:addItem(name, count, md)
  if not ok then return false, err end
  local n = P:getItemCount(name) - before
  if not w.P then
    md = real -- a hook may have changed it
    later(ctx, w.cid, name, n, md)
  end
  if n > 0 then
    ctx.undo[#ctx.undo + 1] = function() takeFrom(P.inventory, name, n, md, P.citizenid); P:inventoryChanged() end
  end
  return true
end

local function remove(ctx, place, name, count, which)
  local id = stashOf(place)
  if id then
    return removing(ctx, function() return Stashes.remove(id, name, count, which) end,
      function(n, c, md) Stashes.put(id, n, c, md) end)
  end
  local w, why = get(ctx, place)
  if not w then return false, why end
  local P = w.P or w.absent
  local ok, gone = removing(ctx, function() return P:removeItem(name, count, which) end,
    function(n, c, md) Inventory.giveBack(P, n, c, md) end)
  if ok and not w.P then for _, g in ipairs(gone) do later(ctx, w.cid, g.name, -g.count, g.md) end end
  return ok, gone
end

S.addItem = { right = "items", people = 2, prepare = function(ctx, who) return reach(ctx, who) end, apply = add }
S.removeItem = { right = "items", people = 2, prepare = function(ctx, who) return reach(ctx, who) end, apply = remove }
S.addStashItem = {
  right = "stashes",
  prepare = function(ctx, id) return reach(ctx, "stash:" .. tostring(id)) end,
  apply = function(ctx, id, ...) return add(ctx, "stash:" .. tostring(id), ...) end,
}
S.removeStashItem = {
  right = "stashes",
  prepare = S.addStashItem.prepare,
  apply = function(ctx, id, ...) return remove(ctx, "stash:" .. tostring(id), ...) end,
}
-- From someone to someone else (a player, a citizenid, "stash:<id>"): the very
-- same copies, with their metadata. which: a stack number, metadata, or an item number (uid).
S.moveItem = {
  right = "items", people = 3,
  prepare = function(ctx, from, to)
    local ok, err = reach(ctx, from)
    if not ok then return false, err end
    return reach(ctx, to)
  end,
  apply = function(ctx, from, to, name, count, which)
    local ok, gone = remove(ctx, from, name, count, which)
    if not ok then return false, gone end
    for _, g in ipairs(gone) do
      local added, err = add(ctx, to, g.name, g.count, g.md)
      if not added then return false, err end
    end
    return true
  end,
}

---------------------------------------------------------------------------
-- Vehicles, homes, your own tables
---------------------------------------------------------------------------

S.addVehicle = {
  right = "vehicles",
  prepare = function(ctx, citizenid, model, opts)
    local v, err = Vehicles.prepare(citizenid, model, opts)
    if not v then return false, err end
    ctx.info.plates = ctx.info.plates or {}
    ctx.vehicles = ctx.vehicles or {}
    ctx.vehicles[#ctx.vehicles + 1] = v
    return true
  end,
  apply = function(ctx)
    local v = table.remove(ctx.vehicles, 1)
    ctx.ops[#ctx.ops + 1] = { q = "veh_insert", p = v.params, min = 1 }
    ctx.info.plates[#ctx.info.plates + 1] = v.plate
    ctx.info.plate = ctx.info.plate or v.plate
    ctx.after[#ctx.after + 1] = function() lsmp.emit("rlx:vehicleAdded", v.plate, v.citizenid, v.model) end
    return true
  end,
}
S.setVehicleOwner = {
  right = "vehicles",
  prepare = function(ctx, plate, citizenid)
    plate = Vehicles.cleanPlate(plate)
    if not plate or type(citizenid) ~= "string" then return false, "invalid parameters" end
    local current = Vehicles.get(plate)
    if not current then return false, "unknown vehicle: " .. plate end
    local ok, why = Hooks.run("setVehicleOwner", { plate = plate, citizenid = citizenid, oldOwner = current.owner }, { "plate", "citizenid", "oldOwner" })
    if not ok then return false, why or E("refused") end
    return true
  end,
  apply = function(ctx, plate, citizenid)
    plate = Vehicles.cleanPlate(plate)
    ctx.ops[#ctx.ops + 1] = { q = "veh_set_owner", p = { citizenid, plate }, min = 1 }
    ctx.after[#ctx.after + 1] = function() lsmp.emit("rlx:vehicleOwnerChanged", plate, citizenid) end
    return true
  end,
}
S.removeVehicle = {
  right = "vehicles",
  prepare = function(ctx, plate)
    plate = Vehicles.cleanPlate(plate)
    if not plate then return false, "invalid plate" end
    local ok, why = Hooks.run("removeVehicle", { plate = plate }, { "plate" })
    if not ok then return false, why or E("refused") end
    return true
  end,
  apply = function(ctx, plate)
    plate = Vehicles.cleanPlate(plate)
    ctx.ops[#ctx.ops + 1] = { q = "veh_delete", p = { plate }, min = 1, message = "unknown vehicle: " .. plate }
    ctx.after[#ctx.after + 1] = function() Vehicles.despawn(plate); lsmp.emit("rlx:vehicleRemoved", plate) end
    return true
  end,
}
S.setPropertyOwner = {
  right = "properties",
  apply = function(ctx, id, citizenid)
    local back = Properties.photo(id)
    local ok, err = Properties.setOwner(id, citizenid, true)
    if not ok then return false, err end
    ctx.undo[#ctx.undo + 1] = back
    return true
  end,
}
-- A query of yours, written with the rest. opts.min: at least so many lines
-- changed, otherwise nothing is done.
S.query = {
  right = "database",
  prepare = function(ctx, sql, params)
    if type(sql) ~= "string" then return false, "query expected" end
    if params ~= nil and type(params) ~= "table" then return false, "parameters: list expected" end
    return true
  end,
  apply = function(ctx, sql, params, opts)
    local min = type(opts) == "table" and Util.toInt(opts.min) or nil
    local op = { sql = sql, p = params or {}, min = min }
    ctx.ops[#ctx.ops + 1] = op
    ctx.queries[#ctx.queries + 1] = op
    return true
  end,
}
-- Inside the core only: a function that does everything or nothing. Last step.
S.run = { internal = true, apply = function(ctx, fn) return fn() end }

---------------------------------------------------------------------------
-- Running
---------------------------------------------------------------------------

local function execute(ctx, steps)
  for _, w in ipairs(ctx.offline) do
    -- They joined while we waited for the database.
    local src = PlayerByCitizen[w.cid]
    if src and Players[src] then w.P = Players[src]
    else
      local absent, err = Offline.open(w.cid)
      if not absent then return false, err end
      w.absent = absent
    end
  end
  for i, st in ipairs(steps) do
    local def = S[st[1]]
    if def.prepare then
      local ok, err = def.prepare(ctx, table.unpack(st, 2, st.n or 8))
      if not ok then return false, err, i end
    end
  end

  -- From here to the end of the loop nothing waits: nobody sees a half done exchange.
  Transact.nextId = Transact.nextId + 1
  local scope, scopeBefore = "tx" .. Transact.nextId, Store.scope
  local mine = Identity.open()
  Store.held = Store.held + 1
  Store.scope = scope
  local failed, at
  for i, st in ipairs(steps) do
    local good, ok, err = pcall(S[st[1]].apply, ctx, table.unpack(st, 2, st.n or 8))
    if not good then lsmp.warn("[RLX] transaction, " .. st[1] .. ": " .. tostring(ok)); ok, err = false, tostring(ok) end
    if not ok then failed, at = err or E("refused"), i; break end
  end
  for _, w in ipairs(ctx.offline) do
    local op = w.absent and not failed and w.absent:op()
    if op then ctx.ops[#ctx.ops + 1] = op end
  end
  local function putBack()
    Store.scope = scope
    for i = #ctx.undo, 1, -1 do
      local good, err = pcall(ctx.undo[i])
      if not good then lsmp.error("[RLX] transaction, putting back: " .. tostring(err)) end
    end
    -- Neither the steps nor their return leave a line in the statements.
    Store.forget(scope)
  end
  if failed then putBack() end
  Store.scope = scopeBefore
  Store.held = Store.held - 1
  if not failed and #ctx.ops > 0 then
    local ok, err, op = Store.commit(ctx.ops)
    if not ok then
      failed = op and op.short and op.message or err
      Store.held = Store.held + 1
      putBack()
      Store.scope = scopeBefore
      Store.held = Store.held - 1
    end
  end
  Identity.close(mine, failed ~= nil)
  if failed then return false, failed, at end
  if #ctx.ops == 0 then Store.kick() end
  for _, fn in ipairs(ctx.after) do
    local good, err = pcall(fn)
    if not good then lsmp.warn("[RLX] transaction, after: " .. tostring(err)) end
  end
  if #ctx.queries > 0 then
    ctx.info.queries = {}
    for i, op in ipairs(ctx.queries) do
      local r = type(op.result) == "table" and op.result or {}
      ctx.info.queries[i] = { affectedRows = r.affectedRows, insertId = r.insertId }
    end
  end
  return true, ctx.info
end

-- steps = { { "removeMoney", source, 500, "shop" }, { "addItem", source, "bread", 2 }, ... }
-- true and { plate, plates, queries }, or false and the reason. May wait for the database.
function Transact.run(steps)
  local ctx = { who = {}, offline = {}, undo = {}, ops = {}, after = {}, queries = {}, info = {} }
  if type(steps) ~= "table" or #steps == 0 then return false, "no step" end
  if #steps > 200 then return false, "too many steps (200 at most)" end
  for i, st in ipairs(steps) do
    if type(st) ~= "table" or not S[st[1]] then return false, "unknown step: " .. tostring(type(st) == "table" and st[1] or st) end
    local def = S[st[1]]
    -- The characters out of the game first: they are locked together, always in the same order.
    for i = 2, def.people or 1 do
      if type(st[i]) == "string" and not stashOf(st[i]) then
        local ok, err = wanted(ctx, st[i])
        if not ok then return false, err end
      end
    end
  end
  table.sort(ctx.offline, function(a, b) return a.charId < b.charId end)
  local function lock(i)
    if i > #ctx.offline then return execute(ctx, steps) end
    return Characters.alone(ctx.offline[i].charId, lock, i + 1)
  end
  local ok, a = lock(1)
  if not ok then return false, a or E("refused") end
  return true, a
end

-- From another resource: { { fn = "removeMoney", a = <packed arguments> }, ... }.
function Transact.request(from, list)
  if type(list) ~= "table" then return false, "steps expected" end
  local steps = {}
  for i, s in ipairs(list) do
    local def = type(s) == "table" and S[s.fn]
    if not def or def.internal then return false, "unknown step: tx." .. tostring(type(s) == "table" and s.fn or s) end
    local refused = Rights and Rights.refuse(from, def.right)
    local a = type(s.a) == "table" and s.a or {}
    -- An item step can name a stash ("stash:<id>"): the right on stashes too.
    if not refused and Rights and def.right == "items" and (stashOf(a.a1) or stashOf(a.a2)) then
      refused = Rights.refuse(from, "stashes", "tx." .. s.fn)
    end
    if refused then return false, refused end
    steps[i] = table.pack(s.fn, Util.unpack(a))
  end
  return Transact.run(steps)
end
