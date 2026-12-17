-- RLX: seasons and snow (Config.Seasons).
--
-- The snow is a global state, "rlx:snow" = { enabled, native, depth, coverage,
-- tracks, seconds, id }: every client draws it with LS:MP's lsmp.snow
-- (client/seasons.lua), so all players see the same snow, newcomers included.
-- The season ("rlx:season") sets the snow and, when it has a list of
-- weathers, takes turns between them instead of the LS:MP cycle.
-- Both are kept across restarts (lsmp.storage "season" and "snow").

Seasons = { season = "none", mode = "manual", snow = nil, nextWeatherAt = 0, manualUntil = 0, ownsWeather = false }

local function cfg() return Config.Seasons or {} end
local function list() return type(cfg().list) == "table" and cfg().list or {} end

local function num(v, lo, hi, default)
  v = Util.toNumber(v)
  if not v then return default end
  return Util.clamp(v, lo, hi)
end

local function defaultSnow()
  return { enabled = false, native = false, layer = true, depth = 0.22, coverage = 1.0, tracks = true, seconds = 0, id = 0 }
end

-- The season of the real date (calendar mode).
function Seasons.fromCalendar()
  local ok, t = pcall(os.date, "*t")
  local month = ok and type(t) == "table" and t.month or 1
  for name, months in pairs(type(cfg().calendar) == "table" and cfg().calendar or {}) do
    for _, m in ipairs(months) do if m == month then return name end end
  end
  return "none"
end

function Seasons.getSnow() return Util.deepCopy(Seasons.snow or defaultSnow()) end
function Seasons.get() return Seasons.season, Seasons.mode end

-- RLX.SetSnow(true | false | { enabled, native, layer, depth, coverage, tracks }, seconds)
-- layer = false: only the game's own snow, no layer (light on graphics cards).
-- seconds: time for the snow to fall or melt (Config.Seasons.transitionSeconds by default).
function Seasons.setSnow(opts, seconds, quiet)
  local s = Seasons.getSnow()
  if opts == true or opts == false then
    s.enabled, s.native = opts, opts
  elseif type(opts) == "table" then
    if opts.enabled ~= nil then s.enabled = opts.enabled == true end
    if opts.native ~= nil then s.native = opts.native == true elseif opts.enabled ~= nil then s.native = s.enabled end
    if opts.depth ~= nil then s.depth = num(opts.depth, 0.03, 0.8, s.depth) end
    if opts.coverage ~= nil then s.coverage = num(opts.coverage, 0, 1, s.coverage) end
    if opts.tracks ~= nil then s.tracks = opts.tracks ~= false end
    if opts.layer ~= nil then s.layer = opts.layer ~= false end
  else
    return false, "snow options expected: true, false or { enabled, depth, coverage, tracks }"
  end
  s.seconds = num(seconds, 0, 3600, Util.toNumber(cfg().transitionSeconds) or 120)
  s.id = (Util.toInt(s.id) or 0) + 1
  Seasons.snow = s
  lsmp.setGlobalMeta("rlx:snow", s)
  pcall(lsmp.storage.set, "snow", s)
  if not quiet then lsmp.emit("rlx:snowChanged", Util.deepCopy(s)) end
  return true
end

-- Fresh snow: the tracks of every player are erased.
function Seasons.clearTracks()
  lsmp.emitAllClients("rlx:snowClearTracks")
  return true
end

-- RLX.SetSeason("winter" | "spring" | "summer" | "autumn" | "none" | "auto", seconds)
-- "auto": calendar mode (the real date picks the season, checked every minute).
function Seasons.set(name, seconds)
  if type(name) ~= "string" then return false, "season name expected" end
  name = name:lower()
  local mode = "manual"
  if name == "auto" or name == "calendar" then mode, name = "calendar", Seasons.fromCalendar() end
  local def = list()[name]
  if not def and name ~= "none" then
    local names = {}
    for n in pairs(list()) do names[#names + 1] = n end
    table.sort(names)
    return false, "unknown season: " .. name .. " (" .. table.concat(names, ", ") .. ", auto)"
  end
  def = def or {}
  local old = Seasons.season
  Seasons.season, Seasons.mode = name, mode
  lsmp.setGlobalMeta("rlx:season", name)
  pcall(lsmp.storage.set, "season", { name = name, mode = mode })
  -- Its snow: falls or melts.
  local s = Seasons.getSnow()
  if def.snow then
    Seasons.setSnow({ enabled = true, native = def.native ~= false, layer = def.layer ~= false, depth = def.depth or s.depth, coverage = def.coverage or 1.0 }, seconds)
  elseif s.enabled then
    Seasons.setSnow(false, seconds)
  end
  -- Its weathers, from now.
  Seasons.nextWeatherAt = 0
  Seasons.tick()
  if old ~= name then lsmp.emit("rlx:seasonChanged", name, old) end
  return true
end

function Seasons.names()
  local out = {}
  for n in pairs(list()) do out[#out + 1] = n end
  table.sort(out)
  return out
end

-- /weather or RLX.SetWeather: the season leaves the weather alone for that
-- time (forever without minutes); "auto" hands it back.
function Seasons.manualWeather(minutes, auto)
  if auto then
    Seasons.manualUntil, Seasons.nextWeatherAt = 0, 0
    Seasons.ownsWeather = false
    return
  end
  local m = Util.toNumber(minutes)
  Seasons.manualUntil = m and (lsmp.nowMs() + m * 60000) or math.huge
end

-- Every minute: the calendar, then the season's weathers.
function Seasons.tick()
  if Seasons.mode == "calendar" then
    local want = Seasons.fromCalendar()
    if want ~= Seasons.season then Seasons.set("auto") return end
  end
  local w = lsmp.weather
  if not w then return end
  local now = lsmp.nowMs()
  if now < Seasons.manualUntil then return end
  local def = list()[Seasons.season] or {}
  local weathers = type(def.weathers) == "table" and def.weathers or nil
  if weathers and #weathers > 0 then
    if now >= Seasons.nextWeatherAt then
      local pick = tostring(weathers[math.random(#weathers)]):upper()
      local ok, done = pcall(w.set, pick, { transitionMs = 60000 })
      if ok and done then Seasons.ownsWeather = true end
      Seasons.nextWeatherAt = now + math.max(1, Util.toNumber(cfg().weatherMinutes) or 20) * 60000
    end
  elseif Seasons.ownsWeather then
    -- A season without weathers after one with: the LS:MP cycle again.
    pcall(w.resumeCycle, { transitionMs = 30000 })
    Seasons.ownsWeather = false
  end
end

-- At start: what was kept, or Config.Seasons.
function Seasons.init()
  local saved = lsmp.storage.get("season")
  local snow = lsmp.storage.get("snow")
  if type(snow) == "table" then
    -- Restored as it was, without falling again.
    snow.seconds = 0
    Seasons.snow = snow
    lsmp.setGlobalMeta("rlx:snow", snow)
  else
    Seasons.snow = defaultSnow()
    lsmp.setGlobalMeta("rlx:snow", Seasons.snow)
  end
  if type(saved) == "table" and type(saved.name) == "string" then
    Seasons.season, Seasons.mode = saved.name, saved.mode == "calendar" and "calendar" or "manual"
    lsmp.setGlobalMeta("rlx:season", Seasons.season)
    if Seasons.mode == "calendar" and Seasons.fromCalendar() ~= Seasons.season then Seasons.set("auto", 0) end
  elseif cfg().mode == "calendar" then
    Seasons.set("auto", 0)
  elseif type(cfg().season) == "string" and cfg().season ~= "none" then
    Seasons.set(cfg().season, 0)
  else
    lsmp.setGlobalMeta("rlx:season", "none")
  end
  lsmp.createThread(function()
    while true do
      Seasons.tick()
      lsmp.wait(60000)
    end
  end)
end

-- The player command, there even when the admin commands are off.
function Seasons.registerCommands()
  -- /snowlayer [on|off]: a player keeps the layer of snow or not, on their own
  -- screen (it costs frames on modest graphics cards); kept with their account.
  Commands.register("snowlayer", {
    permission = false, console = false,
    params = { { name = "on_off", type = "string", optional = true } },
  }, function(ctx, a)
    -- RP servers: the same snow for everyone (Config.Seasons.playerChoice = false).
    if not (Config.Seasons and Config.Seasons.playerChoice == true) then return ctx.reply(L("snowlayer_server"), "error") end
    local now = Settings.load(ctx.source).snowLayer ~= false
    local want = not now
    if a.on_off then want = a.on_off:lower() == "on" end
    local ok, err = Settings.set(ctx.source, "snowLayer", want)
    if not ok then return ctx.reply(err or "?", "error") end
    lsmp.emitClient(ctx.source, "rlx:settingNet", "snowLayer", want)
    ctx.reply(L(want and "snowlayer_on" or "snowlayer_off"), "success")
  end)
end
