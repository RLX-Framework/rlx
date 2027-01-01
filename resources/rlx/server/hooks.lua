-- RLX: hooks. Before an important action, the framework asks the
-- resources that registered for their opinion: they can cancel it
-- (return false, with a reason) or change it (return a table).
--
-- In another resource (lib/rlx.lua):
--   RLX.AddHook("addMoney", function(data)
--     if data.account == "black_money" and data.amount > 100000 then return false, "too much" end
--   end)
--
-- Another resource's hooks go through a local event, served
-- right away between Lua resources: they must answer without waiting
-- (no lsmp.wait or database inside).

Hooks = { locals = {}, remote = {}, verdicts = {}, nextId = 0 }

-- List of hooks, with what they receive (documentation and checks).
Hooks.NAMES = {
  addMoney = true,        -- { source, account, amount, reason }
  removeMoney = true,     -- { source, account, amount, reason }
  setMoney = true,        -- { source, account, amount, reason }
  setJob = true,          -- { source, job, grade, oldJob, oldGrade }
  setGang = true,         -- { source, gang, grade, oldGang, oldGrade }
  setDuty = true,         -- { source, onDuty }
  addItem = true,         -- { source, item, count, metadata }
  removeItem = true,      -- { source, item, count, metadata }
  addItemOffline = true,    -- { citizenid, item, count, metadata }        a character out of the game
  removeItemOffline = true, -- { citizenid, item, count, metadata, slot }
  useItem = true,         -- { source, item, slot, metadata }
  giveItem = true,        -- { source, target, item, count, slot }
  giveMoney = true,       -- { source, target, account, amount }
  createCharacter = true, -- { source, lsmpId, firstname, lastname, dob, sex, height }
  selectCharacter = true, -- { source, lsmpId, charId }
  deleteCharacter = true, -- { source, lsmpId, charId }
  paycheck = true,        -- { source, account, amount, job, grade }
  respawn = true,         -- { source, position }
  playerConnecting = true,-- { lsmpId, name, guest }
  spawn = true,           -- { source, charId, position, model, firstSpawn }
  addLicense = true,      -- { source, license }
  removeLicense = true,   -- { source, license }
  addWeapon = true,       -- { source, weapon, ammo }
  removeWeapon = true,    -- { source, weapon }
  addVehicle = true,      -- { citizenid, model, plate, garage }
  spawnVehicle = true,    -- { source, plate, citizenid, model, coords }
  addSocietyMoney = true, -- { society, amount, reason }
  removeSocietyMoney = true,
  setSocietyMoney = true,
  openStash = true,       -- { source, stash, label }
  stashDeposit = true,    -- { source, stash, item, count }
  stashTake = true,       -- { source, stash, item, count }
  jobAction = true,       -- { source, action, target }
  target = true,          -- { source, option, info }
  craft = true,           -- { source, recipe, count, bench }
  equipWeapon = true,     -- { source, item, serial, slot }
  sleeper = true,         -- { source, citizenid, coords }      false: no character asleep (your own persistence)
  vehicleRestore = true,  -- { plate, citizenid, model, place }  false: not put back (your own persistence)
  dropItem = true,        -- { source, item, count, slot }
  lockVehicle = true,     -- { source, netId, plate, locked }
  buyItem = true,         -- { source, shop, item, count, price, account }  (changeable: price, count)
  sellItem = true,        -- { source, shop, item, count, price, account }  (changeable: price, count)
  enterProperty = true,   -- { source, property, force }
  buyProperty = true,     -- { source, property, price, account }  (changeable: price)
  sellProperty = true,    -- { source, property, price }  (changeable: price)
  givePropertyKey = true, -- { property, target }  target: a source or a citizenid
  removePropertyKey = true, -- { property, target }
  changePropertyLocks = true, -- { property }
  lockProperty = true,    -- { property, locked }
  transferMoney = true,   -- { source, from, to, amount, fee, account, toAccount, reason }  (changeable: amount, fee, reason)
  giveVehicleKeys = true, -- { source, plate, temporary }
  removeVehicleKeys = true, -- { source, plate }
  storeVehicle = true,    -- { plate, garage }  (changeable: garage)
  setVehicleOwner = true, -- { plate, citizenid, oldOwner }
  removeVehicle = true,   -- { plate }
  issueDocument = true,   -- { source, kind, license, plate }  kind: "id", "license", "vehicle", "badge"
  issueBankCard = true,   -- { source, iban }
  revive = true,          -- { source }
  logout = true,          -- { source }
  teleport = true,        -- { source, coords, heading }  (changeable: coords, heading)
  setInstance = true,     -- { source, dimension, withVehicle }  (dimension 0 = the normal world)
  setSkin = true,         -- { source, skin }  (changeable: skin)
  setOutfit = true,       -- { source, outfit }  (changeable: outfit)
  setName = true,         -- { source, firstname, lastname, oldFirstname, oldLastname }  (changeable: firstname, lastname)
  setStatus = true,       -- { source, status, value, old }  (changeable: value; not called by the decay over time)
  runCommand = true,      -- { source, command, line }  a command typed by a player in the chat
  spawnObject = true,     -- { type, id, coords, heading, dimension, owner, state, resource }  changeable: coords, heading, dimension, owner, state
  interactObject = true,  -- { source, id, type, action }
  removeObject = true,    -- { source, id, type }
  createReport = true,    -- { source, category, message, target, data }  changeable: category, message, data
  claimReport = true,     -- { source, id, category }
  replyReport = true,     -- { source, id, text, fromStaff }  changeable: text
  closeReport = true,     -- { source, id, note, byAuthor }  changeable: note
}

-- Resources can create their own hooks: a name with ":"
-- ("garage:spawn"), run by RLX.RunHook("garage:spawn", data).
function Hooks.valid(name)
  return type(name) == "string" and (Hooks.NAMES[name] == true or name:match("^[%w_%-]+:[%w_%-:]+$") ~= nil)
end

-- A hook of this framework itself, or of a Lua file of the same resource.
function Hooks.add(name, fn)
  if not Hooks.valid(name) then error("RLX: unknown hook " .. tostring(name), 2) end
  local list = Hooks.locals[name] or {}
  list[#list + 1] = fn
  Hooks.locals[name] = list
end

-- Another resource registers (lib/rlx.lua does it for you).
function Hooks.register(name, resource)
  if not Hooks.valid(name) then return false, "unknown hook: " .. tostring(name) end
  local set = Hooks.remote[name] or {}
  set[resource] = (set[resource] or 0) + 1
  Hooks.remote[name] = set
  return true
end

function Hooks.unregisterResource(resource)
  for _, set in pairs(Hooks.remote) do set[resource] = nil end
end

-- A resource's answer, while "rlx:hook:<name>" is emitted.
-- from: who answers, nil for an old copy of lib/rlx.lua (the event below).
function Hooks.answer(from, id, verdict)
  local v = Hooks.verdicts[id]
  if not v or type(verdict) ~= "table" then return end
  -- Only a resource that registered this hook answers it; under its own name.
  from = from or verdict.res
  local set = Hooks.remote[v.name]
  if type(from) ~= "string" or not set or not set[from] then return end
  if Rights.known[from] and not Rights.isSure() then return end
  if type(verdict.ms) == "number" and DevTools then DevTools.hookTime(v.name, from, verdict.ms) end
  if verdict.cancel then
    v.cancel = true
    v.reason = v.reason or (type(verdict.reason) == "string" and verdict.reason or nil)
  elseif type(verdict.data) == "table" and not v.cancel then
    v.data = verdict.data
  end
end
lsmp.on("rlx:hookResult", function(id, verdict) Rights.serve(nil, false, function() Hooks.answer(nil, id, verdict) end) end)

-- Asks everyone. Returns the data (modified or not), or false
-- and the reason if someone cancelled. The `source` fields and the
-- protected fields (`keep`) cannot be changed by a hook.
function Hooks.run(name, data, keep)
  local protected = { source = data.source }
  for _, k in ipairs(keep or {}) do protected[k] = data[k] end

  for _, fn in ipairs(Hooks.locals[name] or {}) do
    local t0 = lsmp.nowMs()
    local ok, r, reason = pcall(fn, Util.deepCopy(data))
    if DevTools then DevTools.hookTime(name, "rlx", lsmp.nowMs() - t0) end
    if not ok then
      lsmp.warn("[RLX] hook " .. name .. ": " .. tostring(r))
    elseif r == false then
      return false, reason
    elseif type(r) == "table" then
      data = r
    end
  end

  local set = Hooks.remote[name]
  if set and next(set) then
    Hooks.nextId = Hooks.nextId + 1
    local id = Hooks.nextId
    local v = { cancel = false, data = data, name = name }
    Hooks.verdicts[id] = v
    local ok, err = pcall(lsmp.emit, "rlx:hook:" .. name, id, Util.wireSafe(data))
    Hooks.verdicts[id] = nil
    if not ok then lsmp.warn("[RLX] hook " .. name .. ": " .. tostring(err)) end
    if v.cancel then return false, v.reason end
    data = v.data
  end

  for k, val in pairs(protected) do data[k] = val end
  return data
end
