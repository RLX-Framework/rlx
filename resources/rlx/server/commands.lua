-- RLX: commands.
--
-- Commands.register("setjob", {
--   help = "Give a job",
--   params = { { name = "player", type = "player" }, { name = "job", type = "job" }, { name = "grade", type = "number", optional = true } },
--   false: everyone; nil: "rlx.command.<name>"
-- }, function(ctx, args) ... ctx.reply("Done") end)
--
-- Types: player (id or "me", loaded character), playerId (connected id),
-- number, int, string, text (the whole rest of the line), item, job, gang,
-- account. The handler runs in an lsmp.createThread (it can wait).
--
-- Players type commands in the chat ("/setjob 3 police 2") or the
-- F8 console: the client sends the line, the server runs it with the
-- player's permissions (lsmp.executeCommand).

Commands = { list = {} }

local function reply(source, text, kind)
  if source then
    lsmp.emitClient(source, "rlx:notify", tostring(text), kind or "info", nil)
    lsmp.emitClient(source, "rlx:chatSystem", tostring(text))
  else
    lsmp.log("[RLX] " .. tostring(text))
  end
end
Commands.reply = reply

-- A parameter's name in the server's language ("param_<name>" in shared/locales.lua).
function Commands.paramLabel(name) return Lhas("param_" .. tostring(name)) and L("param_" .. name) or tostring(name) end

local function usage(name, params)
  local parts = {}
  for _, p in ipairs(params or {}) do
    local label = Commands.paramLabel(p.name)
    parts[#parts + 1] = p.optional and ("[" .. label .. "]") or ("<" .. label .. ">")
  end
  return table.concat(parts, " ")
end

-- Converts the typed words according to the parameters. Returns args or nil, error.
local function parse(source, params, argv, raw)
  local args = {}
  for i, p in ipairs(params or {}) do
    local word = argv[i]
    if p.type == "text" then
      -- Everything left from this word on.
      local rest = raw
      for _ = 1, i - 1 do rest = rest:gsub("^%s*%S+", "", 1) end
      word = Util.trim(rest)
      if word == "" then word = nil end
    end
    if word == nil then
      if not p.optional then return nil, E("cmd_missing", Commands.paramLabel(p.name)) end
    else
      local v
      if p.type == "player" or p.type == "playerId" then
        local id = (word == "me" and source) or Util.toInt(word)
        if not id or not lsmp.playerExists(id) then return nil, E("cmd_bad_player", word) end
        if p.type == "player" and not Players[id] then return nil, E("cmd_not_loaded") end
        v = id
      elseif p.type == "number" then
        v = Util.toNumber(word)
        if not v then return nil, E("cmd_bad_number", Commands.paramLabel(p.name), word) end
      elseif p.type == "int" then
        v = Util.toInt(word)
        if not v then return nil, E("cmd_bad_number", Commands.paramLabel(p.name), word) end
      elseif p.type == "item" then
        -- unknown: an item that no longer exists can still be named (removeitem).
        if not Registry.items[word] and not p.unknown then return nil, E("cmd_bad_item", word) end
        v = word
      elseif p.type == "job" then
        if not Registry.jobs[word] then return nil, E("cmd_bad_job", word) end
        v = word
      elseif p.type == "gang" then
        if not Registry.gangs[word] then return nil, E("cmd_bad_gang", word) end
        v = word
      elseif p.type == "account" then
        if not Registry.accounts[word] then return nil, E("cmd_bad_account", word) end
        v = word
      else
        v = word
      end
      args[p.name] = v
    end
  end
  return args
end

-- Makes a command visible to players (F8 console, chat suggestions).
function Commands.announce(name, info, from)
  if type(name) ~= "string" or not name:match("^[%w_%.:%-]+$") then return false, "invalid name" end
  info = type(info) == "table" and info or {}
  Commands.list[name:lower()] = {
    name = name:lower(),
    help = info.help and tostring(info.help) or "",
    usage = info.usage and tostring(info.usage) or "",
    permission = type(info.permission) == "string" and info.permission or nil,
    resource = from,
  }
  if Commands.ready then
    -- Grouped: several commands registered at once go together.
    if not Commands.pending then
      Commands.pending = true
      setTimeout(function()
        Commands.pending = false
        lsmp.emitAllClients("rlx:commands", Commands.forClient())
      end, 300)
    end
  end
  return true
end

function Commands.forClient()
  local out = {}
  for _, c in pairs(Commands.list) do out[#out + 1] = { name = c.name, help = c.help, usage = c.usage } end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- The commands a player may run (the console: all), matching a search
-- (name or description, case ignored).
function Commands.forPlayer(source, search)
  local needle = type(search) == "string" and search ~= "" and search:lower():gsub("^/", "") or nil
  local out = {}
  for _, c in pairs(Commands.list) do
    local can = source == nil or not c.permission or lsmp.perms.has(source, c.permission)
    local match = not needle or c.name:find(needle, 1, true) or c.help:lower():find(needle, 1, true)
    if can and match then out[#out + 1] = { name = c.name, help = c.help, usage = c.usage } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

function Commands.register(name, opts, handler)
  opts = opts or {}
  -- No help given: the translation "help_<name>" (shared/locales.lua).
  if opts.help == nil and Lhas("help_" .. name) then opts.help = L("help_" .. name) end
  local permission = opts.permission
  if permission == nil then permission = "rlx.command." .. name end
  if permission then lsmp.perms.declare(permission, opts.help) end
  local display = {}
  for _, p in ipairs(opts.params or {}) do
    display[#display + 1] = { name = p.name, help = p.help, type = (p.type == "number" or p.type == "int") and "number" or "string", optional = p.optional == true }
  end
  local okReg, registered = pcall(lsmp.registerCommand, name, { help = opts.help, params = display, permission = permission }, function(argv, raw, source)
    lsmp.createThread(function()
      if source == nil and opts.console == false then return reply(nil, L("cmd_need_player")) end
      local args, err = parse(source, opts.params, argv or {}, raw or "")
      if not args then
        reply(source, err .. "  " .. L("cmd_usage", name, usage(name, opts.params)), "error")
        return
      end
      local ctx = {
        source = source,
        player = source and Players[source] or nil,
        raw = raw,
        reply = function(text, kind) reply(source, text, kind) end,
      }
      -- Restricted commands are logged (logs module).
      if permission and Logs and Logs.who then
        Logs.write("admin", "/" .. name .. " " .. tostring(raw or ""), source and Logs.who(source) or "console", "admin")
      end
      local ok, e = pcall(handler, ctx, args)
      if not ok then
        lsmp.warn("[RLX] command " .. name .. ": " .. tostring(e))
        reply(source, L("cmd_error", tostring(e)), "error")
      end
    end)
  end)
  -- A name LS:MP keeps for itself: not offered, the caller is told.
  if not okReg or registered == false then
    lsmp.debug("[RLX] command name refused by LS:MP: " .. name .. " (" .. tostring(okReg and lsmp.getLastError() or registered) .. ")")
    return false
  end
  Commands.announce(name, { help = opts.help, usage = usage(name, opts.params), permission = permission or nil }, "rlx")
  return true
end

-- Another name for a command (a line "/help x" runs "/commands x").
Commands.aliases = {}

-- A resource stops: its commands are no longer offered to players.
function Commands.unregisterResource(resource)
  local changed = false
  for name, c in pairs(Commands.list) do
    if c.resource == resource then Commands.list[name] = nil; changed = true end
  end
  if changed then lsmp.emitAllClients("rlx:commands", Commands.forClient()) end
end

---------------------------------------------------------------------------
-- Line typed by a player (chat or F8)
---------------------------------------------------------------------------

local rate = {}

lsmp.onClient("rlx:cmd", function(source, line)
  if type(line) ~= "string" then return end
  line = Util.trim(line):gsub("^/", "")
  if line == "" or #line > 512 then return end
  local t = lsmp.getTickCount()
  local r = rate[source]
  if not r or t - r.start > 3000 then r = { start = t, n = 0 }; rate[source] = r end
  r.n = r.n + 1
  if r.n > 6 then return end
  local name = line:match("^(%S+)")
  local alias = Commands.aliases[name:lower()]
  if alias then line = alias .. line:sub(#name + 1) end
  local hooked, why = Hooks.run("runCommand", { source = source, command = (line:match("^(%S+)") or name):lower(), line = line }, { "command", "line" })
  if not hooked then
    reply(source, why or L("cmd_denied", name), "error")
    return
  end
  local res = lsmp.executeCommand(source, line)
  if res == "unknown" or res == "invalid" then
    reply(source, L("cmd_unknown", name), "error")
  elseif res == "denied" then
    reply(source, L("cmd_denied", name), "error")
  elseif res == nil then
    lsmp.warn("[RLX] the resource lacks the commands.execute capability: players cannot run commands")
  end
end)

lsmp.on("playerLeave", function(source) rate[source] = nil end)

---------------------------------------------------------------------------
-- Built-in commands
---------------------------------------------------------------------------

local function P(src) return Players[src] end

local function done(ctx, ok, err)
  if ok then ctx.reply(L("cmd_done"), "success") else ctx.reply(err or "?", "error") end
end

function Commands.registerBuiltins()
  if Modules.on("adminCommands") then
    Commands.registerExtraAdmin()
    Commands.register("setjob", {
      params = { { name = "player", type = "player" }, { name = "job", type = "job" }, { name = "grade", type = "int", optional = true } },
    }, function(ctx, a) done(ctx, P(a.player):setJob(a.job, a.grade)) end)

    Commands.register("setgang", {
      params = { { name = "player", type = "player" }, { name = "gang", type = "gang" }, { name = "grade", type = "int", optional = true } },
    }, function(ctx, a) done(ctx, P(a.player):setGang(a.gang, a.grade)) end)

    Commands.register("giveaccountmoney", {
      params = { { name = "player", type = "player" }, { name = "account", type = "account" }, { name = "amount", type = "int" } },
    }, function(ctx, a) done(ctx, P(a.player):addAccountMoney(a.account, a.amount, "admin")) end)

    Commands.register("setaccountmoney", {
      params = { { name = "player", type = "player" }, { name = "account", type = "account" }, { name = "amount", type = "int" } },
    }, function(ctx, a) done(ctx, P(a.player):setAccountMoney(a.account, a.amount, "admin")) end)

    Commands.register("givemoney", {
      params = { { name = "player", type = "player" }, { name = "amount", type = "int" } },
    }, function(ctx, a) done(ctx, P(a.player):addMoney(a.amount, "admin")) end)

    Commands.register("giveitem", {
      params = { { name = "player", type = "player" }, { name = "item", type = "item" }, { name = "count", type = "int", optional = true } },
    }, function(ctx, a) done(ctx, P(a.player):addItem(a.item, a.count or 1)) end)

    Commands.register("removeitem", {
      params = { { name = "player", type = "player" }, { name = "item", type = "item", unknown = true }, { name = "count", type = "int", optional = true } },
    }, function(ctx, a) done(ctx, P(a.player):removeItem(a.item, a.count or 1)) end)

    Commands.register("clearinventory", {
      params = { { name = "player", type = "player" } },
    }, function(ctx, a) done(ctx, P(a.player):clearInventory()) end)

    Commands.register("revive", {
      params = { { name = "player", type = "player", optional = true } },
    }, function(ctx, a)
      local target = a.player or ctx.source
      if not target then return ctx.reply(L("cmd_missing", L("param_player")), "error") end
      done(ctx, Core.revive(target))
    end)

    Commands.register("heal", {
      params = { { name = "player", type = "player", optional = true } },
    }, function(ctx, a)
      local target = a.player or ctx.source
      if not target then return ctx.reply(L("cmd_missing", L("param_player")), "error") end
      lsmp.emitClient(target, "rlx:heal")
      local p = P(target)
      if p then
        p:setMeta("hunger", 100)
        p:setMeta("thirst", 100)
      end
      done(ctx, true)
    end)

    Commands.register("kill", {
      params = { { name = "player", type = "player", optional = true } },
    }, function(ctx, a)
      local target = a.player or ctx.source
      if not target then return ctx.reply(L("cmd_missing", L("param_player")), "error") end
      lsmp.emitClient(target, "rlx:kill")
      done(ctx, true)
    end)

    Commands.register("kick", {
      params = { { name = "player", type = "playerId" }, { name = "reason", type = "text", optional = true } },
    }, function(ctx, a)
      done(ctx, lsmp.kickPlayer(a.player, L("kicked_by_admin", a.reason or "-")))
    end)

    Commands.register("tp", {
      console = false,
      params = { { name = "x", type = "number" }, { name = "y", type = "number" }, { name = "z", type = "number" } },
    }, function(ctx, a)
      lsmp.emitClient(ctx.source, "rlx:teleport", a.x + 0.0, a.y + 0.0, a.z + 0.0, nil, true)
    end)

    Commands.register("tpm", { console = false }, function(ctx)
      lsmp.emitClient(ctx.source, "rlx:tpm")
    end)

    Commands.register("goto", {
      console = false,
      params = { { name = "player", type = "playerId" } },
    }, function(ctx, a)
      local ped = lsmp.getPlayerPed(a.player)
      local c = ped and lsmp.getEntityCoords(ped)
      if not c then return ctx.reply(L("cmd_bad_player", a.player), "error") end
      local dim = lsmp.getPlayerDimension(a.player)
      if dim ~= lsmp.getPlayerDimension(ctx.source) then lsmp.setPlayerDimension(ctx.source, dim) end
      lsmp.emitClient(ctx.source, "rlx:teleport", c.x + 0.0, c.y + 0.0, c.z + 0.0, nil, false)
    end)

    Commands.register("bring", {
      console = false,
      params = { { name = "player", type = "playerId" } },
    }, function(ctx, a)
      local ped = lsmp.getPlayerPed(ctx.source)
      local c = ped and lsmp.getEntityCoords(ped)
      if not c then return end
      local dim = lsmp.getPlayerDimension(ctx.source)
      if dim ~= lsmp.getPlayerDimension(a.player) then lsmp.setPlayerDimension(a.player, dim) end
      lsmp.emitClient(a.player, "rlx:teleport", c.x + 0.0, c.y + 0.0, c.z + 0.0, nil, false)
    end)

    Commands.register("car", {
      console = false,
      params = { { name = "model", type = "string" } },
    }, function(ctx, a)
      local model = a.model:lower()
      local spot, err = lsmp.callClient(ctx.source, "rlx:vehicleSpot", model)
      if not spot then return ctx.reply(L("vehicle_failed", err or "?"), "error") end
      if spot.error then return ctx.reply(L("vehicle_failed", spot.error), "error") end
      local netId, e = lsmp.createEntity("vehicle", model, { x = spot.x, y = spot.y, z = spot.z }, {
        heading = spot.heading, owner = ctx.source, dimension = lsmp.getPlayerDimension(ctx.source),
      })
      if not netId then return ctx.reply(L("vehicle_failed", e or lsmp.getLastError() or "?"), "error") end
      -- No RLX plate on an admin vehicle (reused netId).
      pcall(lsmp.setEntityMeta, netId, "rlx:plate", nil)
      pcall(lsmp.setEntityMeta, netId, "rlx:props", nil)
      lsmp.emitClient(ctx.source, "rlx:enterVehicle", netId)
      lsmp.emit("rlx:adminVehicle", ctx.source, netId, model)
      ctx.reply(L("vehicle_spawned", model), "success")
    end)

    -- /dv: the vehicle you are in, otherwise the closest one. /dv 20: every
    -- empty vehicle within 20 m . Deleted owned vehicles go
    -- to the impound (they are no longer in the world).
    local ERRORS = { permission = "err_permission", ["not-found"] = "err_not_found", invalid = "err_invalid" }
    local function deleteVehicle(netId)
      local plate = Vehicles.plateOf(netId)
      local ok, e = lsmp.deleteEntity(netId)
      -- An owned vehicle: to the impound (a persistent one must not come back).
      if ok and plate and plate ~= lsmp.null and Vehicles.spawned[plate] == netId then Vehicles.lost(plate, "dv") end
      if ok then return true end
      local code = e or (lsmp.getLastError and lsmp.getLastError()) or "?"
      return false, ERRORS[code] and E(ERRORS[code]) or tostring(code)
    end

    local function occupied(netId)
      for _, src in ipairs(lsmp.getPlayers()) do
        local ped = lsmp.getPlayerPed(src)
        if ped and lsmp.getVehiclePedIsIn(ped) == netId then return true end
      end
      return false
    end

    Commands.register("dv", {
      console = false,
      params = { { name = "radius", type = "number", optional = true } },
    }, function(ctx, a)
      local ped = lsmp.getPlayerPed(ctx.source)
      local c = ped and lsmp.getEntityCoords(ped)
      local dim = lsmp.getPlayerDimension(ctx.source)
      local targets = {}
      if a.radius and a.radius > 0 then
        if not c then return ctx.reply(L("no_vehicle"), "error") end
        for _, netId in ipairs(Util.entitiesInRadius(c, math.min(a.radius, 500), { types = { "vehicle" }, dimension = dim })) do
          if not occupied(netId) then targets[#targets + 1] = netId end
        end
        if #targets == 0 then return ctx.reply(L("dv_done", 0), "info") end
      else
        local veh = ped and lsmp.getVehiclePedIsIn(ped)
        if not veh and c then
          veh = Util.closestEntity(c, { types = { "vehicle" }, maxRadius = 6.0, dimension = dim })
        end
        if not veh then
          -- The player's game also sees the traffic: ask it.
          local found = lsmp.callClient(ctx.source, "rlx:dvTarget", 6.0)
          if math.type(found) == "integer" then
            veh = found
          elseif Util.isVec(found) then
            -- A car LS:MP does not synchronize: only this game can remove it.
            local left = Util.toInt(lsmp.callClient(ctx.source, "rlx:dvCleanup", { Util.vec(found) })) or 1
            if left > 0 then return ctx.reply(L("dv_kept"), "error") end
            return ctx.reply(L("dv_done", 1), "success")
          end
        end
        if not veh then return ctx.reply(L("no_vehicle"), "error") end
        targets[1] = veh
      end
      -- Where they are and their model, before deleting them (for the game's cleanup).
      local deleted, lastErr = {}, nil
      for _, netId in ipairs(targets) do
        local pos, model = Util.vec(lsmp.getEntityCoords(netId)), lsmp.getEntityModel and lsmp.getEntityModel(netId)
        local ok, e = deleteVehicle(netId)
        if ok then
          if pos then deleted[#deleted + 1] = { x = pos.x, y = pos.y, z = pos.z, model = model } end
        else
          lastErr = e
        end
      end
      if #deleted == 0 then return ctx.reply(L("dv_failed", lastErr or "?"), "error") end
      local left = Util.toInt(lsmp.callClient(ctx.source, "rlx:dvCleanup", deleted)) or 0
      local n = #deleted - left
      if n <= 0 then return ctx.reply(L("dv_kept"), "error") end
      ctx.reply(L("dv_done", n) .. (left > 0 and (" " .. L("dv_some_kept", left)) or ""), "success")
    end)

    Commands.register("coords", { console = false }, function(ctx)
      lsmp.emitClient(ctx.source, "rlx:coords")
    end)

    Commands.register("save", {}, function(ctx)
      local n = Core.saveAll(true)
      ctx.reply(L("saved_all", n), "success")
    end)

    Commands.register("rlxplayers", {}, function(ctx)
      local lines = {}
      for src, p in pairs(Players) do
        lines[#lines + 1] = ("#%d %s [%s] %s/%d"):format(src, p:getName(), p.citizenid, p.job, p.jobGrade)
      end
      table.sort(lines)
      if #lines == 0 then lines[1] = "-" end
      for _, l in ipairs(lines) do ctx.reply(l) end
    end)
  end

  if Modules.on("playerCommands") then
    Commands.registerExtraPlayer()
    Commands.register("logout", { permission = false, console = false }, function(ctx)
      local ok, err = Characters.logout(ctx.source)
      if not ok and err then ctx.reply(err, "error") end
    end)

    Commands.register("duty", { permission = false, console = false }, function(ctx)
      local p = ctx.player
      if not p then return end
      local ok, err = p:setDuty(not p.onDuty)
      if not ok then return ctx.reply(err or "?", "error") end
      ctx.reply(p.onDuty and L("on_duty") or L("off_duty"), "success")
    end)
  end
  Commands.ready = true
end
