-- RLX: administration commands of the modules (weapons, licenses, vehicles,
-- statuses, societies, announcements...). Permission: "rlx.command.<name>".

local function done(ctx, ok, err)
  if ok then ctx.reply(L("cmd_done"), "success") else ctx.reply(err or "?", "error") end
end

local function P(src) return Players[src] end

function Commands.registerExtraAdmin()
  local function M(name) return Modules.on(name) end

  if M("weapons") then
    Commands.register("giveweapon", {
      params = { { name = "player", type = "player" }, { name = "weapon", type = "string" }, { name = "ammo", type = "int", optional = true } },
    }, function(ctx, a) done(ctx, P(a.player):addWeapon(a.weapon, a.ammo or 100)) end)

    Commands.register("clearweapons", {
      params = { { name = "player", type = "player" } },
    }, function(ctx, a) done(ctx, P(a.player):removeAllWeapons()) end)
  end

  if M("licenses") then
    Commands.register("givelicense", {
      help = L("help_givelicense", table.concat((function() local t = {} for k in pairs(Config.Licenses) do t[#t + 1] = k end table.sort(t) return t end)(), ", ")),
      params = { { name = "player", type = "player" }, { name = "license", type = "string" } },
    }, function(ctx, a) done(ctx, P(a.player):addLicense(a.license)) end)

    Commands.register("removelicense", {
      params = { { name = "player", type = "player" }, { name = "license", type = "string" } },
    }, function(ctx, a) done(ctx, P(a.player):removeLicense(a.license)) end)
  end

  if M("vehicles") then
    Commands.register("givecar", {
      params = { { name = "player", type = "player" }, { name = "model", type = "string" } },
    }, function(ctx, a)
      local target = P(a.player)
      local model = a.model:lower()
      local spot = lsmp.callClient(a.player, "rlx:vehicleSpot", model)
      if not spot or spot.error then return ctx.reply(L("vehicle_failed", spot and spot.error or "?"), "error") end
      local plate, err = Vehicles.add(target.citizenid, model)
      if not plate then return ctx.reply(L("vehicle_failed", err or "?"), "error") end
      local netId, e2 = Vehicles.spawn(plate, { x = spot.x, y = spot.y, z = spot.z }, { heading = spot.heading, owner = a.player, warp = true })
      if not netId then return ctx.reply(L("vehicle_failed", e2 or "?"), "error") end
      ctx.reply(L("givecar_done", model, plate), "success")
      target:showNotification(L("givecar_new", model, plate), "success")
    end)
  end

  if M("status") then
    Commands.register("feed", {
      params = { { name = "player", type = "player", optional = true } },
    }, function(ctx, a)
      local p = P(a.player or ctx.source)
      if not p then return ctx.reply(L("cmd_missing", L("param_player")), "error") end
      for name, def in pairs(Registry.statuses) do p:setStatus(name, def.inverse and def.min or def.max) end
      done(ctx, true)
    end)

    Commands.register("setstatus", {
      params = { { name = "player", type = "player" }, { name = "status", type = "string" }, { name = "value", type = "number" } },
    }, function(ctx, a) done(ctx, P(a.player):setStatus(a.status, a.value)) end)
  end

  if M("societies") then
    Commands.register("society", {
      params = { { name = "society", type = "string" }, { name = "amount", type = "int", optional = true } },
    }, function(ctx, a)
      if not Societies.list[a.society] then return ctx.reply(L("society_unknown", a.society), "error") end
      if a.amount then
        local ok, err
        if a.amount >= 0 then ok, err = Societies.addMoney(a.society, a.amount, "admin")
        else ok, err = Societies.removeMoney(a.society, -a.amount, "admin") end
        if not ok then return ctx.reply(err or "?", "error") end
      end
      local s = Societies.get(a.society)
      ctx.reply(("%s : %s $"):format(s.label, Util.formatMoney(s.money)), "info")
    end)
  end

  Commands.register("announce", {
    params = { { name = "text", type = "text" } },
  }, function(ctx, a)
    for src in pairs(Players) do lsmp.emitClient(src, "rlx:notify", a.text, "warning", 10000) end
    lsmp.emit("chat:broadcast", a.text)
    done(ctx, true)
  end)

  Commands.register("freeze", {
    params = { { name = "player", type = "playerId" } },
  }, function(ctx, a)
    lsmp.emitClient(a.player, "rlx:freeze")
    done(ctx, true)
  end)

  Commands.register("fix", { console = false }, function(ctx)
    lsmp.emitClient(ctx.source, "rlx:fixVehicle")
  end)

  -- Fly through walls (ZQSD / WASD, A/E or Q/E to go up and down, Shift: fast).
  Commands.register("noclip", { console = false }, function(ctx)
    lsmp.emitClient(ctx.source, "rlx:noclip")
    Logs.write("admin", "Noclip", ctx.player and ctx.player:getName() or tostring(ctx.source), "warning")
  end)

  -- Weather for everyone (the LS:MP cycle resumes with "auto").
  Commands.register("weather", {
    params = { { name = "weather_type", type = "string" }, { name = "minutes", type = "number", optional = true } },
  }, function(ctx, a)
    local w = lsmp.weather
    if not w then return ctx.reply(L("weather_unavailable"), "error") end
    if a.weather_type:lower() == "auto" then
      if Modules.on("seasons") then Seasons.manualWeather(nil, true); Seasons.tick() end
      return done(ctx, Seasons.ownsWeather or w.resumeCycle({ transitionMs = 15000 }))
    end
    local wanted, known = a.weather_type:upper(), false
    for _, t in ipairs(w.getTypes() or {}) do if t == wanted then known = true end end
    if not known then return ctx.reply(L("weather_unknown", wanted, table.concat(w.getTypes() or {}, ", ")), "error") end
    local ok = w.set(wanted, { transitionMs = 15000, durationMs = a.minutes and math.floor(a.minutes * 60000) or nil })
    if not ok then return ctx.reply(L("refused_capability", tostring(lsmp.getLastError()), "world.weather"), "error") end
    if Modules.on("seasons") then Seasons.manualWeather(a.minutes) end
    done(ctx, true)
  end)

  -- Seasons and snow (Config.Seasons): /season winter, /season auto (the real date).
  if M("seasons") then
    Commands.register("season", {
      help = L("help_season", table.concat(Seasons.names(), ", ")),
      params = { { name = "season_name", type = "string" }, { name = "seconds", type = "number", optional = true } },
    }, function(ctx, a) done(ctx, Seasons.set(a.season_name, a.seconds)) end)

    -- /snow on [seconds], /snow off [seconds], /snow depth <cm>, /snow clear (fresh snow, no tracks).
    Commands.register("snow", {
      params = { { name = "snow_action", type = "string" }, { name = "snow_value", type = "number", optional = true } },
    }, function(ctx, a)
      local act = a.snow_action:lower()
      if act == "on" then return done(ctx, Seasons.setSnow({ enabled = true }, a.snow_value))
      elseif act == "off" then return done(ctx, Seasons.setSnow({ enabled = false }, a.snow_value))
      elseif act == "depth" and a.snow_value then return done(ctx, Seasons.setSnow({ depth = a.snow_value / 100 }, 0))
      elseif act == "clear" then return done(ctx, Seasons.clearTracks()) end
      ctx.reply(L("snow_usage"), "error")
    end)

  end

  -- Game time for everyone (LS:MP 0.6.9+): /time 23 30, /time freeze,
  -- /time play, /time speed 60000 (real time), /time auto. Kept across restarts.
  Commands.register("time", {
    params = { { name = "time_value", type = "string" }, { name = "time_extra", type = "string", optional = true } },
  }, function(ctx, a)
    local clock = Util.api("clock", "set") and lsmp.clock
    if not clock then return ctx.reply(L("clock_unavailable"), "error") end
    local v = a.time_value:lower()
    local opts
    if v == "auto" or v == "reset" then
      pcall(clock.reset)
      lsmp.storage.delete("clock")
      return done(ctx, true)
    elseif v == "freeze" or v == "pause" then
      opts = { paused = true }
    elseif v == "play" or v == "resume" then
      opts = { paused = false }
    elseif v == "speed" then
      local ms = Util.toInt(a.time_extra)
      if not ms or ms < 100 or ms > 3600000 then return ctx.reply(L("time_bad_speed"), "error") end
      opts = { msPerGameMinute = ms }
    else
      local h, m = v:match("^(%d+)[:h](%d+)$")
      h, m = Util.toInt(h or v), Util.toInt(m or a.time_extra or 0)
      if not h or not m or h < 0 or h > 23 or m < 0 or m > 59 then return ctx.reply(L("time_bad_hour"), "error") end
      opts = { hours = h, minutes = m }
    end
    local ok, r = pcall(clock.set, opts)
    if not ok or not r then return ctx.reply(L("refused_capability", tostring(ok and lsmp.getLastError() or r), "world.clock"), "error") end
    -- Kept: put back on the next rlx start (reload included).
    local saved = lsmp.storage.get("clock")
    if type(saved) ~= "table" then saved = {} end
    for k, val in pairs(opts) do saved[k] = val end
    local now = clock.get and clock.get()
    if now and opts.hours == nil then saved.hours, saved.minutes = now.hours, now.minutes end
    lsmp.storage.set("clock", saved)
    done(ctx, true)
  end)

  -- /movepoint [id]: the points around you (or the one named), then move it
  -- where you stand, go to it, or put it back where its resource placed it.
  if M("points") then
    local function menu(src, opts)
      local ok, res = pcall(lsmp.callClient, src, { name = "rlx:ui", timeoutMs = 300000 }, "menu", opts)
      if not ok or res == lsmp.null then return nil end
      return res
    end
    Commands.register("movepoint", {
      console = false,
      params = { { name = "point", type = "string", optional = true } },
    }, function(ctx, a)
      local me = Players[ctx.source] and Players[ctx.source]:getCoords()
      if not me then return end
      local id = a.point
      if not id then
        local list = Points.near(me, 60.0)
        if #list == 0 then return ctx.reply(L("movepoint_none"), "error") end
        local items = {}
        for i, p in ipairs(list) do
          if i > 40 then break end
          items[#items + 1] = { label = p.id, rightLabel = ("%.0f m"):format(p.distance) .. (p.moved and " *" or ""), value = p.id,
            description = ("%s%s"):format(tostring(p.owner), p.text and (" — " .. tostring(p.text)) or "") }
        end
        id = menu(ctx.source, { title = L("movepoint_title"), subtitle = L("movepoint_sub"), items = items })
        if not id then return end
      end
      local p = Points.list[tostring(id)]
      if not p then return ctx.reply(L("movepoint_unknown", tostring(id)), "error") end
      local choice = menu(ctx.source, { title = p.id, subtitle = tostring(p.owner), items = {
        { label = L("movepoint_here"), value = "here" },
        { label = L("movepoint_goto"), value = "goto" },
        { label = L("movepoint_reset"), value = "reset", disabled = p.origin == nil },
      } })
      if choice == "here" then
        me = Players[ctx.source] and Players[ctx.source]:getCoords()
        if not me then return end
        local ok, err = Points.move(p.id, { x = me.x, y = me.y, z = me.z })
        if not ok then return ctx.reply(err or "?", "error") end
        Logs.write("admin", "Point moved", ("%s: %s -> %.2f, %.2f, %.2f"):format(ctx.player and ctx.player:getName() or "?", p.id, me.x, me.y, me.z), "info")
        ctx.reply(L("movepoint_done", p.id), "success")
      elseif choice == "goto" then
        lsmp.emitClient(ctx.source, "rlx:teleport", p.coords.x, p.coords.y, p.coords.z, nil, false)
      elseif choice == "reset" then
        Points.move(p.id, nil)
        ctx.reply(L("movepoint_reset_done", p.id), "success")
      end
    end)
  end

  Commands.register("setmaxchars", {
    params = { { name = "player", type = "playerId" }, { name = "count", type = "int" } },
  }, function(ctx, a)
    local lsmpId = lsmp.getPlayerLsmpId(a.player)
    if not lsmpId then return ctx.reply(L("no_lsmp_account"), "error") end
    if a.count < 1 or a.count > 20 then return ctx.reply(L("invalid_amount"), "error") end
    local res, err = DB.run("user_set_max", { a.count, lsmpId })
    done(ctx, res ~= nil, err)
  end)

  Commands.register("setjoboffline", {
    params = { { name = "citizenid", type = "string" }, { name = "job", type = "job" }, { name = "grade", type = "int", optional = true } },
  }, function(ctx, a) done(ctx, Offline.setJob(a.citizenid:upper(), a.job, a.grade)) end)
end

-- Player side: their job and licenses.
function Commands.registerExtraPlayer()
  -- /help [search] (or /commands): the commands this player may run (menu),
  -- the console: the list.
  local function help(ctx, a)
    local list = Commands.forPlayer(ctx.source, a.search)
    if ctx.source then
      lsmp.emitClient(ctx.source, "rlx:help", list, a.search)
      return
    end
    for _, c in ipairs(list) do lsmp.log("/" .. c.name .. (c.usage ~= "" and (" " .. c.usage) or "") .. (c.help ~= "" and (" - " .. c.help) or "")) end
  end
  local helpOpts = { help = L("help_help"), permission = false, params = { { name = "search", type = "text", optional = true } } }
  Commands.register("commands", helpOpts, help)
  if not Commands.register("help", helpOpts, help) then Commands.aliases.help = "commands" end

  Commands.register("job", { permission = false, console = false }, function(ctx)
    local p = ctx.player
    if not p then return end
    local j = p:getJob()
    ctx.reply(("%s - %s%s"):format(j.label, j.grade_label, j.hasDuty and (j.onDuty and L("duty_tag_on") or L("duty_tag_off")) or ""), "info")
  end)
end
