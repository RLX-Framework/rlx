-- RLX Dispatch (server): alerts for the jobs on duty, calls of citizens,
-- F6 > Calls. Uses only RLX's public API (blips, menus, job actions).

-- This resource changes nothing in the game through RLX (rlx rights in the console).
RLX.DeclareRights({})

local T = RLX.Translator(Locales)

-- Seconds since 1970 (LS:MP clock; os.time if missing).
local function now()
  local ok, ms = pcall(function() return lsmp.nowMs() end)
  if ok and math.type(ms) == "integer" then return ms // 1000 end
  return os.time()
end

local alerts = {}   -- [id] = alert
local nextId = 0

local function num(v) return tonumber(v) end
local function vec(c)
  if type(c) ~= "table" and type(c) ~= "userdata" then return nil end
  local x, y, z = num(c.x), num(c.y), num(c.z)
  if not x or not y then return nil end
  return { x = x + 0.0, y = y + 0.0, z = (z or 0.0) + 0.0 }
end

local function jobList(job)
  if type(job) == "string" then return { job } end
  local out = {}
  if type(job) == "table" then for _, j in ipairs(job) do if type(j) == "string" then out[#out + 1] = j end end end
  return out
end

local function hasJob(alert, job)
  for _, j in ipairs(alert.jobs) do if j == job then return true end end
  return false
end

local function jobLabel(name)
  local def = RLX.GetJob(name)
  return def and def.label or name
end

-- The units who receive a job's alerts: its players on duty.
local function unitsOf(alert)
  local out, seen = {}, {}
  for _, job in ipairs(alert.jobs) do
    for _, src in ipairs(RLX.GetPlayersByJob(job, true) or {}) do
      if not seen[src] then seen[src] = true; out[#out + 1] = src end
    end
  end
  return out
end

-- What a unit's game gets: the card on screen and the blips (drawn and
-- animated by their game: flashing icon, pulsing circle).
local function forClient(a)
  return { id = a.id, code = a.code, title = a.title, text = a.text, coords = a.coords, radius = a.radius, sprite = a.sprite,
    color = a.color, icon = a.icon, jobs = a.jobs, at = a.at, left = math.max(1, a.duration - (now() - a.at)), takenBy = a.takenBy }
end

local function close(id)
  local alert = alerts[id]
  if not alert then return false end
  alerts[id] = nil
  for _, src in ipairs(unitsOf(alert)) do lsmp.emitClient(src, "rlx_dispatch:closed", id) end
  lsmp.emit("rlx_dispatch:closed", id)
  return true
end

-- Too many alerts for a job: the oldest go.
local function trim(job)
  local list = {}
  for _, a in pairs(alerts) do if hasJob(a, job) then list[#list + 1] = a end end
  table.sort(list, function(a, b) return a.id < b.id end)
  for i = 1, #list - DispatchConfig.maxAlerts do close(list[i].id) end
end

-- An alert: def = { job, title, text, coords, caller, code, icon, sprite,
-- color, radius, duration }. Returns its id, and how many units received it.
local function send(def)
  if type(def) ~= "table" then return nil, "definition expected" end
  local jobs = jobList(def.job)
  local coords = vec(def.coords)
  if #jobs == 0 then return nil, "job expected" end
  if not coords then return nil, "coords expected" end
  nextId = nextId + 1
  local cfg = DispatchConfig.blip
  local alert = {
    id = nextId, jobs = jobs, coords = coords,
    title = tostring(def.title or "?"):sub(1, 64), text = def.text and tostring(def.text):sub(1, 200) or "",
    code = def.code and tostring(def.code):sub(1, 12) or nil, icon = def.icon and tostring(def.icon):sub(1, 16) or nil,
    sprite = math.tointeger(def.sprite) or cfg.sprite, color = math.tointeger(def.color) or cfg.color,
    radius = tonumber(def.radius) and math.min(tonumber(def.radius), 500.0) or nil,
    caller = math.tointeger(def.caller), at = now(),
    duration = math.max(10, math.min(tonumber(def.duration) or DispatchConfig.duration, 3600)),
  }
  alerts[alert.id] = alert
  local units = unitsOf(alert)
  local data = forClient(alert)
  for _, src in ipairs(units) do lsmp.emitClient(src, "rlx_dispatch:new", data) end
  for _, job in ipairs(jobs) do trim(job) end
  local reached = #units
  lsmp.emit("rlx_dispatch:alert", alert.id, { jobs = jobs, title = alert.title, text = alert.text, coords = coords, caller = alert.caller })
  -- Gone after its duration (closed before: nothing to do).
  local id = alert.id
  setTimeout(function() lsmp.createThread(function() close(id) end) end, alert.duration * 1000)
  return alert.id, reached
end

local function ago(at)
  local m = math.floor((now() - at) / 60)
  return m < 1 and T("ago_now") or T("ago_min", m)
end

-- The alerts a job sees, newest first.
local function listFor(job)
  local list = {}
  for _, a in pairs(alerts) do if hasJob(a, job) then list[#list + 1] = a end end
  table.sort(list, function(a, b) return a.id > b.id end)
  return list
end

---------------------------------------------------------------------------
-- F6 > Calls
---------------------------------------------------------------------------

local function gps(src, alert)
  lsmp.emitClient(src, "rlx_dispatch:gps", alert.coords)
end

local function take(src, xPlayer, alert)
  alert.takenBy, alert.takenSrc = xPlayer.name, src
  gps(src, alert)
  RLX.Notify(src, T("taken", alert.id), "success")
  local job = xPlayer.job.name
  for _, other in ipairs(RLX.GetPlayersByJob(job, true) or {}) do
    if other ~= src then RLX.Notify(other, T("taken_other", xPlayer.name, alert.id), "info") end
  end
  for _, unit in ipairs(unitsOf(alert)) do lsmp.emitClient(unit, "rlx_dispatch:taken", alert.id, xPlayer.name) end
  if alert.caller and RLX.GetPlayer(alert.caller) then RLX.Notify(alert.caller, T("caller_taken", jobLabel(job)), "success", 8000) end
  lsmp.emit("rlx_dispatch:taken", alert.id, src)
end

local function openCalls(src)
  local xPlayer = RLX.GetPlayer(src)
  if not xPlayer then return end
  local job = xPlayer.job.name
  local list = listFor(job)
  if #list == 0 then return RLX.Notify(src, T("no_calls"), "info") end
  local items = {}
  for i, a in ipairs(list) do
    items[i] = {
      label = ("#%d  %s"):format(a.id, a.title), value = a.id,
      rightLabel = ago(a.at) .. (a.takenBy and "  ✔" or ""),
      description = (a.text ~= "" and a.text or a.title) .. (a.takenBy and (" — " .. T("taken_by", a.takenBy)) or ""),
    }
  end
  local id = RLX.OpenMenu(src, { title = T("calls"), subtitle = jobLabel(job), items = items })
  local alert = id and alerts[id]
  if not alert then return end
  local choice = RLX.OpenMenu(src, { title = ("#%d  %s"):format(alert.id, alert.title), subtitle = alert.text, items = {
    { label = T("take"), value = "take", disabled = alert.takenSrc == src },
    { label = T("gps"), value = "gps" },
    { label = T("close"), value = "close" },
  } })
  -- Checked again: still on the job, the call still there.
  xPlayer = RLX.GetPlayer(src)
  if not choice or not xPlayer or not alerts[alert.id] or not hasJob(alert, xPlayer.job.name) then return end
  if choice == "take" then take(src, xPlayer, alert)
  elseif choice == "gps" then gps(src, alert); RLX.Notify(src, T("gps_set"), "info")
  elseif choice == "close" then close(alert.id); RLX.Notify(src, T("closed", alert.id), "success") end
end

RLX.RegisterJobAction({
  id = "calls", label = T("calls"), description = T("calls_desc"),
  job = DispatchConfig.jobs, onDuty = true, order = 1,
}, function(source) openCalls(source) end)

-- The client's "last call" key: GPS to the newest call of the player's job.
lsmp.onClient("rlx_dispatch:last", function(source)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer or not xPlayer.job.onDuty then return end
  local a = listFor(xPlayer.job.name)[1]
  if not a then return RLX.Notify(source, T("no_last"), "info") end
  gps(source, a)
  RLX.Notify(source, T("gps_set") .. " #" .. a.id, "info")
end)

---------------------------------------------------------------------------
-- Citizens: /911, /ems...
---------------------------------------------------------------------------

for _, c in ipairs(DispatchConfig.commands or {}) do
  local label = jobLabel(c.job)
  RLX.RegisterCommand(c.name, {
    help = T("call_help", label, c.name), permission = false, console = false,
    params = { { name = "message", type = "text", optional = true } },
  }, function(ctx, a)
    local xPlayer = ctx.player
    if not xPlayer then return end
    if not a.message or a.message == "" then return ctx.reply(T("call_empty", c.name), "error") end
    local ok, left = RLX.Cooldown(ctx.source, "dispatch:" .. c.name, DispatchConfig.cooldown * 1000)
    if not ok then return ctx.reply(T("call_wait", math.ceil((left or 0) / 1000)), "error") end
    local coords = RLX.GetPlayerCoords(ctx.source)
    local _, reached = send({ job = c.job, title = T("call_title", xPlayer.name), text = a.message, coords = coords, caller = ctx.source, sprite = c.sprite, color = c.color, code = c.code, icon = c.icon })
    if (reached or 0) > 0 then ctx.reply(T("call_sent", reached), "success") else ctx.reply(T("call_nobody"), "warning") end
  end)
end

---------------------------------------------------------------------------
-- API for the other server resources
---------------------------------------------------------------------------

lsmp.onCall("rlx_dispatch:send", function(caller, def)
  if caller ~= nil then return nil end
  return send(def)
end)
lsmp.onCall("rlx_dispatch:close", function(caller, id)
  if caller ~= nil then return nil end
  return close(math.tointeger(id))
end)
lsmp.onCall("rlx_dispatch:list", function(caller, job)
  if caller ~= nil then return nil end
  local out = {}
  for i, a in ipairs(listFor(tostring(job))) do
    out[i] = { id = a.id, title = a.title, text = a.text, coords = a.coords, at = a.at, takenBy = a.takenBy, caller = a.caller }
  end
  return out
end)

-- A unit comes on duty (or arrives, or changes job): the calls in progress.
local function syncUnit(src)
  local x = RLX.GetPlayer(src)
  local list = {}
  if x and x.job.onDuty then
    for _, a in ipairs(listFor(x.job.name)) do list[#list + 1] = forClient(a) end
  end
  lsmp.emitClient(src, "rlx_dispatch:sync", list)
end
for _, ev in ipairs({ "playerLoaded", "dutyChanged", "jobChanged" }) do
  RLX.On(ev, function(src) syncUnit(src) end)
end
lsmp.on("rlx_dispatch:resync", function() for _, p in ipairs(RLX.GetPlayers() or {}) do syncUnit(p.source) end end)
lsmp.createThread(function() for _, p in ipairs(RLX.GetPlayers() or {}) do syncUnit(p.source) end end)

lsmp.on("playerLeave", function(src)
  for _, a in pairs(alerts) do
    if a.caller == src then a.caller = nil end
    if a.takenSrc == src then a.takenSrc = nil end
  end
end)
