-- RLX: what each resource may do.
--
-- 1. Who is calling. A resource says its name when it calls rlx; LS:MP does not check
--    it. rlx does: LS:MP refuses to register a call name twice and says which
--    resource owns it. A resource that registers a name nobody could guess thus proves
--    who it is. rlx then gives it, alone, the name of a private channel, and
--    knows every call that comes through it (the library does all this by itself).
--
-- 2. What it may do. A resource says what it needs:
--      RLX.DeclareRights({ money = "Sells items", items = "Gives what was bought" })
--    It then gets exactly that. The server owner sees the list (`rlx rights`, or the
--    admin panel) and refuses or accepts each line.
--
-- Config.Rights.mode:
--   "open"    a resource that declares nothing keeps every right (the older ones work).
--   "strict"  nothing without a declaration AND the owner's agreement; a resource
--             that did not prove who it is changes nothing.
--
-- Reading is always allowed: a right is needed to change something.
-- A resource with "sandbox": false has the whole machine: nothing holds against it.

Rights = {
  channels = {},   -- [secret] = resource
  known = { rlx = true }, -- [resource] = true: proved who it is since it started
  declared = {},   -- [resource] = { [right] = reason }
  used = {},       -- [resource] = { [right] = calls }: what it really uses
  told = {}, proofs = {},
  certified = nil, -- false: this LS:MP does not say who owns a name
}

-- The rights, in the order they are shown.
Rights.LIST = { "money", "items", "vehicles", "characters", "players", "societies", "properties", "stashes", "world", "registry", "hooks", "database", "staff" }
local VALID = {}
for _, r in ipairs(Rights.LIST) do VALID[r] = true end

-- function -> right. What is not here needs none (reading, menus, notifications,
-- points, blips, props...).
local FUNCTIONS = {
  money = { "transferMoney", "addAccountMoneyOffline", "issueBankCard" },
  items = { "useItem", "dropItem", "craft", "buyFromShop", "sellToShop", "issueIdCard", "issueLicenseCard", "issueVehiclePapers", "issueBadge",
    "registerWeaponSerial", "unregisterWeaponSerial", "addItemOffline", "removeItemOffline" },
  vehicles = { "addVehicle", "setVehicleProperties", "setVehicleGarage", "setVehicleOwner", "removeVehicle", "spawnOwnedVehicle", "storeVehicle",
    "spawnVehicle", "giveVehicleKeys", "removeVehicleKeys", "setVehicleLocked" },
  characters = { "applySkin", "setOutfit", "resetOutfit", "setJobOffline", "setGangOffline", "removeSleeper" },
  players = { "logout", "revive", "setRespawnDelay", "setPlayerCoords", "freezePlayer", "setPlayerInvincible", "setPlayerInstance", "leaveInstance",
    "ragdollPlayer", "setPlayerSetting", "playPlayerAnim", "stopPlayerAnim", "playSyncScene", "stopSyncScene", "attachObject", "detachObject", "detachAllObjects" },
  societies = { "registerSociety", "addSocietyMoney", "removeSocietyMoney", "setSocietyMoney" },
  properties = { "addProperty", "removeProperty", "setPropertyOwner", "givePropertyKey", "removePropertyKey", "setPropertyLocked", "setPropertyData",
    "enterProperty", "exitProperty", "addPropertyInterior", "buyProperty", "sellProperty", "changePropertyLocks" },
  stashes = { "registerStash", "openStash", "addStashItem", "removeStashItem", "clearStash" },
  world = { "setClock", "setWeather", "setSeason", "setSnow", "clearSnowTracks" },
  registry = { "registerJob", "registerGang", "registerItem", "registerLicense", "registerStatus", "registerAccount", "registerWeapon", "registerShop",
    "removeShop", "addRecipe", "removeRecipe", "addCraftingBench", "removeCraftingBench" },
  hooks = { "registerHook", "registerPlayerMethod" },
  staff = { "claimReport", "replyReport", "closeReport", "spectatePlayer", "stopSpectating", "capturePlayerView", "resetProfile", "getRights" },
}
-- xPlayer method -> right.
local METHODS = {
  money = { "addAccountMoney", "removeAccountMoney", "setAccountMoney", "addMoney", "removeMoney", "setMoney" },
  items = { "setMaxWeight", "addItem", "removeItem", "setItemMetadata", "moveItem", "splitItem", "clearInventory",
    "addWeapon", "removeWeapon", "setWeaponAmmo", "addWeaponAmmo", "removeAllWeapons", "equipWeapon", "unequipWeapon", "setWeaponDurability",
    "repairWeapon", "addWeaponComponent", "removeWeaponComponent", "setWeaponTint" },
  characters = { "setName", "setJob", "setDuty", "setGang", "setMeta", "setMetaData", "setSkin", "addLicense", "removeLicense",
    "setStatus", "addStatus", "removeStatus" },
  players = { "setCoords", "kick", "triggerEvent" },
}
Rights.OF, Rights.METHOD = {}, {}
for right, list in pairs(FUNCTIONS) do for _, fn in ipairs(list) do Rights.OF[fn] = right end end
for right, list in pairs(METHODS) do for _, m in ipairs(list) do Rights.METHOD[m] = right end end

local function cfg() return Config.Rights or {} end
function Rights.strict() return cfg().mode == "strict" end

---------------------------------------------------------------------------
-- Who is calling
---------------------------------------------------------------------------

local function hex(n) return (lsmp.randomBytes(n):gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end

-- The resource that registered this call name (lsmp.onCall), or nil. LS:MP says it when
-- it refuses the second registration: "'x' is already handled by resource 'y'".
function Rights.ownerOf(name)
  local ok, r = pcall(lsmp.onCall, name, function() end)
  if ok then
    if type(r) == "function" then pcall(r) end
    return nil
  end
  local head = "'" .. name .. "' is already handled by resource '"
  local from, to = tostring(r):find(head, 1, true)
  return from and tostring(r):sub(to + 1):match("^([^']+)'") or nil
end

lsmp.onCall("rlx:whoami", function() end)
Rights.certified = Rights.ownerOf("rlx:whoami") == lsmp.getResourceName()
if not Rights.certified then
  lsmp.warn("[RLX] rights: this version of LS:MP does not let RLX check which resource is calling. Resources are believed when they give their name.")
end

-- Is this caller sure? (`serve` below notes the calls that are not.)
local unsure = setmetatable({}, { __mode = "k" })
function Rights.isSure()
  local co = coroutine.running()
  return not (co and unsure[co])
end

-- Runs a call from a resource. sure: it proved who it is.
local function serve(from, sure, fn, ...)
  local co = coroutine.running()
  local before = co and unsure[co]
  if co then unsure[co] = not sure or nil end
  local r = table.pack(pcall(fn, from, ...))
  if co then unsure[co] = before end
  if not r[1] then error(r[2], 0) end
  return table.unpack(r, 2, r.n)
end
Rights.serve = serve

-- Set by server/api.lua: invoke(from, fn, args) -> reply; query(from, sql, params) -> reply.
Rights.invoke, Rights.query = nil, nil

local function answer(name, id, reply, fn)
  if not pcall(lsmp.emit, name, id, reply) then
    lsmp.emit(name, id, { ok = false, err = "result cannot be sent (" .. tostring(fn) .. ")" })
  end
end

local function openChannel(resource)
  local secret = hex(24)
  Rights.channels[secret] = { resource = resource, offs = {} }
  Rights.known[resource] = true
  local offs = Rights.channels[secret].offs
  offs[1] = lsmp.on("rlx:req:" .. secret, function(id, fn, args)
    answer("rlx:res:" .. secret, id, serve(resource, true, Rights.invoke, fn, args), fn)
  end)
  -- The same for the calls that wait (JavaScript, SQL). Registered by rlx: also the
  -- proof, for the library, that the channel really comes from rlx.
  offs[2] = lsmp.onCall("rlx:ch:" .. secret, function(source, kind, a, b)
    if source ~= nil then return nil end
    if kind == "sql" then return serve(resource, true, Rights.query, a, b) end
    return serve(resource, true, Rights.invoke, a, b)
  end)
  return secret
end

-- The library introduces itself: N is a call name it has just registered.
lsmp.on("rlx:hello", function(name)
  if not Rights.certified or type(name) ~= "string" or #name ~= 39 or not name:match("^rlx:cb:%x+$") then return end
  local resource = Rights.ownerOf(name)
  if not resource then return end
  local n = 0
  for _, c in pairs(Rights.channels) do if c.resource == resource then n = n + 1 end end
  -- A resource has two engines at most (Lua and JavaScript).
  if n >= 4 then return end
  local secret = openChannel(resource)
  lsmp.createThread(function() lsmp.call(name, secret) end)
end)

-- Before the channel is open (the main part of a script), each call carries its own
-- proof: a call name registered for it alone. Everybody hears a local event, and
-- could repeat it with other arguments: rlx reads the call back to the resource, which
-- confirms with a second name that only it can register.
local function proved(from, proof, fn, args)
  if not Rights.certified then return true end
  if type(proof) ~= "string" or #proof ~= 38 or not proof:match("^rlx:p:%x+$") then return false end
  if Rights.ownerOf(proof) ~= from then return false end
  lsmp.emit("rlx:confirm", proof, fn, args)
  return Rights.ownerOf(proof .. ":ok") == from
end

lsmp.on("rlx:req", function(from, id, fn, args, proof)
  if type(from) ~= "string" then return end
  if proof ~= nil and Rights.proofs[proof] then return end -- repeated by someone else
  local sure = proved(from, proof, fn, args)
  if proof ~= nil and sure and Rights.certified then
    Rights.proofs[proof] = true
    setTimeout(function() Rights.proofs[proof] = nil end, 5000)
  end
  answer("rlx:res:" .. from, id, serve(from, sure, Rights.invoke, fn, args), fn)
end)

lsmp.onCall("rlx:api", function(source, from, fn, args)
  if source ~= nil then return nil end -- never from a player
  return serve(tostring(from or "?"), not Rights.certified, Rights.invoke, fn, args)
end)

-- Database for sandboxed resources (which do not have lsmp.mysql): RLX.DB. Waits for
-- the database. proof: like above (a call goes to rlx alone: nothing to read back).
lsmp.onCall("rlx:db", function(source, sql, params, from, proof)
  if source ~= nil then return nil end
  local who = type(from) == "string" and from:match("^[%w_%-%.]+$") and from or "?"
  local sure = not Rights.certified or (type(proof) == "string" and #proof == 38 and proof:match("^rlx:p:%x+$") ~= nil and Rights.ownerOf(proof) == who)
  return serve(who, sure, Rights.query, sql, params)
end)

lsmp.on("resourceStop", function(name)
  for secret, c in pairs(Rights.channels) do
    if c.resource == name then
      for _, off in ipairs(c.offs) do if type(off) == "function" then pcall(off) end end
      Rights.channels[secret] = nil
    end
  end
  Rights.known[name], Rights.declared[name], Rights.used[name] = nil, nil, nil
end)

---------------------------------------------------------------------------
-- What it may do
---------------------------------------------------------------------------

-- The owner's choices: { [resource] = { [right] = true (accepted) | false (refused) } }.
local choices
local function owner(resource)
  if not choices then
    choices = lsmp.storage.get("rights")
    if type(choices) ~= "table" then choices = {} end
  end
  return choices[resource] or {}
end

-- What Config.Rights.resources says of a resource: true, false or nil per right.
local function configured(resource, right)
  local list = type(cfg().resources) == "table" and cfg().resources[resource]
  if list == nil then return nil end
  if list == "all" or list == true then return true end
  if list == "none" or list == false then return false end
  if type(list) ~= "table" then return nil end
  if list[right] ~= nil then return list[right] == true end
  for _, r in ipairs(list) do if r == right then return true end end
  return false
end

-- The owner's answer for a right: true, false, or nil (not answered).
function Rights.choice(resource, right)
  local c = owner(resource)[right]
  if c ~= nil then return c end
  return configured(resource, right)
end

-- May this resource do it? true, or false and why ("undeclared", "refused", "waiting", "unsure", "impostor").
function Rights.allowed(resource, right, sure)
  if resource == nil or resource == "rlx" and sure then return true end
  -- Someone else speaks under the name of a resource that proved who it is.
  if not sure and Rights.known[resource] then return false, "impostor" end
  if Rights.choice(resource, right) == false then return false, "refused" end
  local d = Rights.declared[resource]
  if d and not d[right] then return false, "undeclared" end
  if Rights.strict() then
    if not sure then return false, "unsure" end
    if Rights.choice(resource, right) ~= true then return false, "waiting" end
  end
  return true
end

local WHY = {
  impostor = "another resource speaks under its name",
  undeclared = "it did not declare this right (RLX.DeclareRights)",
  refused = "the server owner refused it",
  waiting = "the server owner has not accepted it yet",
  unsure = "it did not prove who it is (an old copy of lib/rlx.lua? load @rlx/lib/rlx.lua)",
}

-- nil when it may run; otherwise the reason to give back ("right_missing:money").
function Rights.refuse(resource, right, what)
  local ok, why = Rights.allowed(resource, right, Rights.isSure())
  if ok then
    local u = Rights.used[resource] or {}
    u[right] = (u[right] or 0) + 1
    Rights.used[resource] = u
    return nil
  end
  local key = tostring(resource) .. ":" .. right .. ":" .. why
  if not Rights.told[key] then
    Rights.told[key] = true
    local hint = (why == "waiting" or why == "refused") and (" Accept: rlx rights accept " .. tostring(resource) .. " " .. right) or ""
    lsmp.warn(("[RLX] rights: %s may not touch \"%s\"%s: %s.%s"):format(tostring(resource), right, what and " (" .. what .. ")" or "", WHY[why], hint))
  end
  return "right_missing:" .. right
end

-- The right a call needs, or nil.
function Rights.needed(fn, args)
  if fn == "player" then
    local method = args and args.a2
    if method == "callOriginal" then method = args.a3 end
    return Rights.METHOD[method], "xPlayer." .. tostring(method)
  end
  return Rights.OF[fn], fn
end

-- RLX.DeclareRights({ money = "why", items = "why" }) or ({ "money", "items" }).
function Rights.declare(resource, list)
  if type(list) ~= "table" then return false, "rights: list expected" end
  if not Rights.isSure() and Rights.known[resource] then return false, "right_missing:identity" end
  local out = {}
  for k, v in pairs(list) do
    local right, reason = k, v
    if type(k) == "number" then right, reason = v, "" end
    if not VALID[right] then
      return false, ("unknown right: %s (known: %s)"):format(tostring(right), table.concat(Rights.LIST, ", "))
    end
    out[right] = type(reason) == "string" and reason:sub(1, 200) or ""
  end
  local before = Rights.declared[resource]
  if before then
    -- A second declaration removes rights, never adds one.
    for right in pairs(out) do if not before[right] then return false, "rights already declared: say everything at once" end end
  end
  Rights.declared[resource] = out
  if Rights.strict() then
    local waiting = {}
    for _, right in ipairs(Rights.LIST) do if out[right] and Rights.choice(resource, right) == nil then waiting[#waiting + 1] = right end end
    if #waiting > 0 then
      lsmp.warn(("[RLX] rights: %s asks for: %s. See: rlx rights %s. Accept: rlx rights accept %s"):format(resource, table.concat(waiting, ", "), resource, resource))
    end
  end
  return true
end

-- The owner answers. value: true, false, or nil (no answer any more). right nil: every
-- right the resource declares (or every right, when it declares nothing).
function Rights.set(resource, right, value)
  if type(resource) ~= "string" or not resource:match("^[%w_%-%.]+$") then return false, "resource expected" end
  if resource == "rlx" then return false, "rlx keeps its rights" end
  if right ~= nil and not VALID[right] then
    return false, ("unknown right: %s (known: %s)"):format(tostring(right), table.concat(Rights.LIST, ", "))
  end
  owner(resource)
  local mine = choices[resource] or {}
  if right then mine[right] = value
  elseif value == nil then mine = {}
  else for _, r in ipairs(Rights.LIST) do
    local d = Rights.declared[resource]
    if not d or d[r] then mine[r] = value end
  end end
  choices[resource] = next(mine) and mine or nil
  lsmp.storage.set("rights", choices)
  pcall(lsmp.storage.flush)
  for key in pairs(Rights.told) do if key:sub(1, #resource + 1) == resource .. ":" then Rights.told[key] = nil end end
  lsmp.emit("rlx:rightsChanged", resource)
  return true
end

-- { mode, certified, rights = { names }, resources = { { name, known, declared, rights = { { name, reason, declared, choice, allowed, why, calls } } } } }.
function Rights.view(only)
  local names, seen = {}, {}
  local function add(n) if n ~= "rlx" and not seen[n] and (only == nil or only == n) then seen[n] = true; names[#names + 1] = n end end
  owner("")
  for n in pairs(Rights.known) do add(n) end
  for n in pairs(Rights.declared) do add(n) end
  for n in pairs(Rights.used) do add(n) end
  for n in pairs(choices) do add(n) end
  table.sort(names)
  local out = { mode = Rights.strict() and "strict" or "open", certified = Rights.certified == true, rights = Rights.LIST, resources = {} }
  for _, n in ipairs(names) do
    local d, used = Rights.declared[n], Rights.used[n] or {}
    local r = { name = n, known = Rights.known[n] == true, declared = d ~= nil, rights = {} }
    for _, right in ipairs(Rights.LIST) do
      local choice = Rights.choice(n, right)
      local answer = owner(n)[right]
      if (d and d[right] ~= nil) or used[right] or answer ~= nil or (not d and not Rights.strict()) then
        local ok, why = Rights.allowed(n, right, Rights.known[n] == true or not Rights.certified)
        r.rights[#r.rights + 1] = { name = right, reason = d and d[right] or nil, declared = d ~= nil and d[right] ~= nil, choice = choice, answer = answer, allowed = ok, why = why, calls = used[right] or 0 }
      end
    end
    out.resources[#out.resources + 1] = r
  end
  return out
end

-- rlx rights | rlx rights <resource> | rlx rights accept|refuse|reset <resource> [right]
function Rights.command(reply, a, b, c)
  local verbs = { accept = true, refuse = true, reset = true }
  if a and verbs[a] then
    if not b then return reply("rlx rights " .. a .. " <resource> [right]", "error") end
    local value
    if a == "accept" then value = true elseif a == "refuse" then value = false end
    local ok, why = Rights.set(b, c and c:lower() or nil, value)
    if not ok then return reply(why, "error") end
    return reply(("rlx rights: %s %s: %s"):format(b, c and c:lower() or "(all)", a == "reset" and "back to the default" or a == "accept" and "accepted" or "refused"), "success")
  end
  local v = Rights.view(a)
  reply(("RLX rights: %s mode%s"):format(v.mode, v.certified and "" or " (this LS:MP does not let RLX check who is calling)"))
  if #v.resources == 0 then return reply(a and ("  " .. a .. ": nothing known (not started, or it never called RLX)") or "  no resource") end
  for _, r in ipairs(v.resources) do
    if a then
      reply(("  %s%s%s"):format(r.name, r.known and "" or " (identity not proved)", r.declared and "" or " (declares nothing: RLX.DeclareRights)"))
      for _, x in ipairs(r.rights) do
        reply(("    %-7s %-10s %s%s"):format(x.allowed and "yes" or (x.why == "waiting" and "waiting" or "NO"), x.name,
          x.reason and x.reason ~= "" and x.reason or "", x.calls > 0 and (" [used " .. x.calls .. "x]") or ""))
      end
    else
      local yes, no = {}, {}
      for _, x in ipairs(r.rights) do if x.allowed then yes[#yes + 1] = x.name else no[#no + 1] = x.name end end
      reply(("  %-20s %s%s"):format(r.name, r.declared and (#yes > 0 and table.concat(yes, ", ") or "nothing") or (v.mode == "strict" and "declares nothing" or "everything (declares nothing)"),
        #no > 0 and ("  | NOT: " .. table.concat(no, ", ")) or ""))
    end
  end
  if not a then reply("  rlx rights <resource> for the details; rlx rights accept|refuse|reset <resource> [right]") end
end
