-- RLX: server life cycle (arrivals, departures, saves, paychecks, death,
-- module start).

Core = { version = Util.VERSION }

-- Version of lib/rlx.lua: the same as the framework. Resources load the one
-- rlx exports ("@rlx/lib/rlx.lua"); an older copy kept inside a resource
-- still works (frozen protocol, see server/api.lua) and is reported at start.
Core.LIB_VERSION = Core.version

-- The LS:MP capabilities of manifest.json still granted (the server owner can
-- take one away in the admin panel; the same check runs in every resource
-- that loads lib/rlx.lua). Said once, at start.
do
  local ok, missing = pcall(function()
    local has = lsmp.perms.hasCapability
    if type(has) ~= "function" then return nil end
    local man = lsmp.json.decode(lsmp.readResourceFile("manifest.json") or "")
    local out = {}
    for c, why in pairs(type(man) == "table" and type(man.capabilities) == "table" and man.capabilities or {}) do
      if not has(c) then out[#out + 1] = c .. " (" .. tostring(why) .. ")" end
    end
    table.sort(out)
    return out
  end)
  if ok and missing and #missing > 0 then
    lsmp.warn("[RLX] rlx: not granted by the server, these features will not work: " .. table.concat(missing, "; ")
      .. ". Grant them in the admin panel: Resources > rlx > Permissions.")
  end
end

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------

-- force: every character, otherwise only the changed ones.
-- Waits for the database: in a handler or an lsmp.createThread.
function Core.saveAll(force)
  local n = 0
  for _, P in pairs(Players) do
    if (force or P.dirty) and not P.guest then
      Store.touch("char", P.charId, P)
      n = n + 1
    end
  end
  return Store.commit() and n or 0
end

---------------------------------------------------------------------------
-- Death and revive
---------------------------------------------------------------------------

local deathAt = {}    -- [source] = getTickCount() of the death
local deathDelay = {} -- [source] = seconds before respawning, for this death
local deathKiller = {}
Core.respawnDelay = nil -- RLX.SetRespawnDelay(seconds): every next death

local function delayOf(src)
  return deathDelay[src] or Core.respawnDelay or Config.Death.respawnSeconds
end

lsmp.on("playerDeath", function(src, killerId)
  local P = Players[src]
  if not P then return end
  deathAt[src] = lsmp.getTickCount()
  deathDelay[src] = Core.respawnDelay
  deathKiller[src] = killerId
  P:setMeta("isDead", true)
  -- The death screen counts this delay (it may differ from the config).
  if Core.respawnDelay and Modules.on("death") then lsmp.emitClient(src, "rlx:deathDelay", Core.respawnDelay) end
  lsmp.emit("rlx:playerDied", src, killerId)
end)

-- RLX.SetRespawnDelay(seconds [, source]).
function Core.setRespawnDelay(seconds, src)
  seconds = Util.toNumber(seconds)
  if seconds then seconds = math.max(0, math.min(math.floor(seconds), 3600)) end
  if not src then
    Core.respawnDelay = seconds
    return true
  end
  if not Players[src] or not deathAt[src] then return false, "not dead" end
  deathDelay[src] = seconds
  local left = math.max(0, delayOf(src) - (lsmp.getTickCount() - deathAt[src]) / 1000)
  if Modules.on("death") then lsmp.emitClient(src, "rlx:deathDelay", math.ceil(left)) end
  return true
end

function Core.deathInfo(src)
  local P = Players[src]
  if not P then return nil end
  if not P:isDead() or not deathAt[src] then return { dead = P:isDead() == true } end
  local since = (lsmp.getTickCount() - deathAt[src]) / 1000
  return { dead = true, since = math.floor(since), respawnIn = math.max(0, math.ceil(delayOf(src) - since)), killer = deathKiller[src] }
end

-- The player asks to respawn at the hospital (after the delay).
function Core.respawn(src)
  local P = Players[src]
  if not P or not Modules.on("death") or not P:isDead() then return nil end
  local since = deathAt[src] and (lsmp.getTickCount() - deathAt[src]) or math.huge
  if since < (delayOf(src) - 1) * 1000 then return nil, "too early" end
  local h = Config.Death.hospital
  local data, why = Hooks.run("respawn", { source = src, position = { x = h.x, y = h.y, z = h.z, heading = h.heading } })
  if not data then return nil, why end
  local pos = Util.isVec(data.position) and Util.toNumber(data.position.z) and data.position or h
  if Config.Death.loseInventory and Modules.on("inventory") then P:clearInventory() end
  if Config.Death.loseCash and P:getMoney() > 0 then P:setMoney(0, "death") end
  if Config.Death.loseWeapons and Modules.on("weapons") then P:removeAllWeapons() end
  P:setMeta("isDead", false)
  deathAt[src], deathDelay[src], deathKiller[src] = nil, nil, nil
  lsmp.emit("rlx:playerRespawned", src)
  return { x = pos.x + 0.0, y = pos.y + 0.0, z = pos.z + 0.0, heading = (Util.toNumber(Util.field(pos, "heading")) or 0) + 0.0 }
end

-- Revived on the spot (/revive command, ambulance resource...).
function Core.revive(src)
  local P = Players[src]
  if not P then return false, E("cmd_not_loaded") end
  local hooked, why = Hooks.run("revive", { source = src })
  if not hooked then return false, why or E("refused") end
  P:setMeta("isDead", false)
  deathAt[src], deathDelay[src], deathKiller[src] = nil, nil, nil
  lsmp.emitClient(src, "rlx:revive")
  lsmp.emit("rlx:playerRevived", src)
  return true
end

---------------------------------------------------------------------------
-- Arrivals and departures
---------------------------------------------------------------------------

lsmp.on("playerPreConnection", function(p)
  if p.guest and not Config.AllowGuests then
    p.deny(L("guest_denied"))
    return
  end
  if p.lsmpId then
    for _, src in ipairs(lsmp.getPlayers()) do
      if lsmp.getPlayerLsmpId(src) == p.lsmpId then
        if Config.DuplicateAccount == "deny" then
          p.deny(L("already_connected"))
          return
        end
        lsmp.kickPlayer(src, L("replaced_session"))
      end
    end
  end
  local data, why = Hooks.run("playerConnecting", { lsmpId = p.lsmpId, name = p.name, guest = p.guest })
  if not data then p.deny(why or L("refused")) end
end)

lsmp.on("playerLeave", function(src, name, reason)
  deathAt[src], deathDelay[src], deathKiller[src] = nil, nil, nil
  if Players[src] then
    -- unload detaches the player before waiting for the database; the
    -- session is forgotten right after this immediate part.
    lsmp.createThread(function() Characters.unload(src, "leave:" .. tostring(reason)) end)
  end
  Characters.forget(src)
end)

---------------------------------------------------------------------------
-- Paycheck
---------------------------------------------------------------------------

function Core.paycheck()
  local cfg = Config.Paycheck
  local list = {}
  for src, P in pairs(Players) do list[src] = P end
  for src, P in pairs(list) do
    local job = Registry.jobs[P.job]
    local grade = job and job.grades[P.jobGrade]
    local amount = grade and grade.salary or 0
    local onDuty = (not job or not job.duty) or P.onDuty or not cfg.requireDuty
    if amount > 0 and onDuty then
      local data = Hooks.run("paycheck", { source = src, account = cfg.account, amount = amount, job = P.job, grade = P.jobGrade }, { "job", "grade" })
      if data and Util.toInt(data.amount) and data.amount > 0 and Registry.accounts[data.account] then
        -- Paid by the company? Without enough money, no paycheck.
        local steps = { { "addAccountMoney", src, data.account, data.amount, "paycheck" } }
        if cfg.fromSociety and Modules.on("societies") and job and job.society and Societies.list[P.job] then
          table.insert(steps, 1, { "removeSocietyMoney", P.job, data.amount, "paycheck:" .. P.citizenid })
        end
        if Transact.run(steps) then
          P:showNotification(L("paycheck", Util.formatMoney(data.amount)), "success")
        end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

Registry.load()
Commands.registerBuiltins()
Reports.registerCommands()
if Modules.on("seasons") then Seasons.registerCommands() end
DevTools.registerCommand()
lsmp.perms.declare("rlx.command", L("perm_command"))
pcall(lsmp.perms.declare, "rlx.afk.bypass", L("perm_afk_bypass"))

-- Regular save (timers are not coroutines: a
-- thread is started so it can wait for the database).
setInterval(function()
  lsmp.createThread(function() Core.saveAll(false) end)
end, math.max(10, Config.SaveIntervalSeconds) * 1000)

if Modules.on("paycheck") then
  setInterval(function()
    lsmp.createThread(Core.paycheck)
  end, math.max(1, Config.Paycheck.intervalMinutes) * 60000)
end

if Modules.on("status") then
  setInterval(function()
    lsmp.createThread(Status.tick)
  end, math.max(5, Config.Status.intervalSeconds) * 1000)
end

-- Time set by /time: noted on stop (where the clock is), put back
-- on start. Without /time, the LS:MP clock runs by itself.
function Core.saveClock()
  local saved = lsmp.storage.get("clock")
  if type(saved) ~= "table" or not Util.api("clock", "get") then return end
  local now = lsmp.clock.get()
  if now then saved.hours, saved.minutes = now.hours, now.minutes end
  lsmp.storage.set("clock", saved)
  pcall(lsmp.storage.flush)
end

function Core.restoreClock()
  local c = lsmp.storage.get("clock")
  if type(c) ~= "table" or not Util.api("clock", "set") then return end
  local opts = { hours = Util.toInt(c.hours), minutes = Util.toInt(c.minutes) or 0, paused = c.paused == true, msPerGameMinute = Util.toInt(c.msPerGameMinute) }
  if not opts.hours then opts.minutes = nil end
  local ok, r = pcall(lsmp.clock.set, opts)
  if not ok or not r then lsmp.warn("[RLX] /time clock not restored: " .. tostring(ok and lsmp.getLastError() or r)) end
end

lsmp.on("serverStop", function()
  Core.stopping = true
  Core.saveClock()
  local n = Core.saveAll(true)
  -- Players who left on shutdown ("shutdown") finish their save.
  local waited = 0
  while next(Characters.flushing) and waited < 3000 do
    lsmp.wait(50)
    waited = waited + 50
  end
  Store.close(1500)
  if Modules.on("logs") then Logs.flush() end
  lsmp.log("[RLX] shutdown: " .. n .. " character(s) saved")
end)

-- A resource stops: everything it had plugged into RLX goes away.
lsmp.on("resourceStop", function(name)
  if name ~= lsmp.getResourceName() then
    Hooks.unregisterResource(name)
    Extend.unregisterResource(name)
    Points.unregisterResource(name)
    Commands.unregisterResource(name)
    JobActions.unregisterResource(name)
    Targets.unregisterResource(name)
    Cron.unregisterResource(name)
    Screens.unregisterResource(name)
    ZoneWatch.unregisterResource(name)
    Crafting.unregisterResource(name)
    Compat.unregisterResource(name)
    Objects.unregisterResource(name)
    return
  end
  -- Reload (development mode): players stay connected, their
  -- character is noted to resume it on restart.
  if not Core.stopping then Characters.rememberForResume() end
  Core.saveClock()
  Core.saveAll(true)
  Store.close(1500)
end)

-- Bridge self-test between resources: the answers of the resources that
-- use lib/rlx.lua must arrive WHILE emitting (local events
-- served right away between Lua resources). Otherwise hooks
-- cannot work: the console says so clearly.
function Core.probe()
  local acks, old = {}, {}
  local off = lsmp.on("rlx:probeAck", function(res, version)
    acks[#acks + 1] = tostring(res)
    -- Version 1 did not give its number.
    local v = version or 1
    if Util.versionOlder(v, Core.LIB_VERSION) then old[#old + 1] = tostring(res) .. " (" .. tostring(v) .. ")" end
  end)
  lsmp.emit("rlx:probe")
  local sync = #acks
  lsmp.wait(1500)
  off()
  Core.bridge = { sync = sync, late = #acks - sync, old = old }
  if #acks - sync > 0 then
    lsmp.warn(("[RLX] bridge: %d late answer(s). Calls work (slower, in threads), but hooks do NOT."):format(#acks - sync))
  else
    lsmp.log(("[RLX] synchronous bridge OK: %d resource(s) connected%s"):format(sync, sync > 0 and (" (" .. table.concat(acks, ", ") .. ")") or ""))
  end
  if #old > 0 then
    lsmp.log(("[RLX] old copy of lib/rlx.lua (works, %s available): %s"):format(Core.LIB_VERSION, table.concat(old, ", ")))
  end
  -- Which position form the server accepts for proximity queries.
  Util.closestEntity({ x = 0.0, y = 0.0, z = 0.0 }, { maxRadius = 1.0 })
  local form = Util.spatialForm()
  lsmp.log("[RLX] proximity queries: " .. (form == "pos" and "table position" or form == "xyz" and "three numbers" or "manual scan"))
end

lsmp.on("serverStart", function()
  Core.probe()
end)

-- Clients that (re)ask for the command list.
lsmp.onCall("rlx:commandList", function() return Commands.forClient() end)
lsmp.onCall("rlx:shared", function() return Registry.shared() end)

-- Last: the first wait marks the resource as started, everything
-- must be registered before.
lsmp.createThread(function()
  if DB.init() then
    Vehicles.init()
    Identity.init()
    Societies.init()
    Stashes.init()
    Drops.init()
    Transactions.init()
    Banking.init()
    Properties.init()
    Reports.init()
    Objects.init()
    -- Starting while players are there: hot reload. The other
    -- resources get time to send their items, jobs... again.
    if #lsmp.getPlayers() > 0 then
      lsmp.wait(1500)
      Characters.resumeAll()
    end
  end
end)
Logs.init()
Core.restoreClock()
if Modules.on("seasons") then Seasons.init() end

lsmp.log("[RLX] framework " .. Core.version .. " loaded")
