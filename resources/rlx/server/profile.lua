-- RLX: what each resource makes RLX do, and how long it takes (rlx profile).
--
-- The profiler of LS:MP (Profiler tab of LSAdmin) counts CPU time where the
-- code runs: when a resource calls RLX, the time shows on rlx. Here it is put
-- back on the resource that asked, function by function, with:
--   * the time each hook adds to the action it watches, per resource;
--   * the wait for the database, per resource, and the slowest queries;
--   * the requests of the players to RLX (inventory, menus...).
-- Always on (Config.Dev.profile = false turns it off), for a few table
-- updates per call. rlx profile reset starts the count again.
--
--   rlx profile               the heaviest of each part
--   rlx profile <resource>    everything about one resource
--   rlx profile reset         start again

Profile = {}

local function cfg() return Config.Dev or {} end
local function now() return lsmp.nowMs() end

function Profile.on() return cfg().profile ~= false end

function Profile.reset()
  Profile.since = now()
  Profile.calls, Profile.hooks, Profile.db, Profile.requests = {}, {}, {}, {}
  Profile.slowest, Profile.warned = {}, {}
end
Profile.reset()

local function add(map, key, ms, fields)
  local e = map[key]
  if not e then
    e = { count = 0, ms = 0, max = 0 }
    for k, v in pairs(fields) do e[k] = v end
    map[key] = e
  end
  e.count = e.count + 1
  e.ms = e.ms + ms
  if ms > e.max then e.max = ms end
  return e
end

-- A call of a resource to RLX (server/api.lua). waits: the call waits for the
-- player (a menu, a form): counted, its time says nothing about RLX.
function Profile.call(res, fn, ms, waits)
  if not Profile.on() then return end
  add(Profile.calls, tostring(res) .. "|" .. tostring(fn), waits and 0 or ms, { resource = tostring(res), name = tostring(fn), waits = waits or nil })
end

-- A hook run by a resource (or by rlx itself) during an action.
function Profile.hook(name, res, ms)
  if not Profile.on() then return end
  add(Profile.hooks, tostring(res) .. "|" .. tostring(name), ms, { resource = tostring(res), name = tostring(name) })
end

-- A request of a player to RLX (inventory, menus, characters...).
function Profile.request(name, ms)
  if not Profile.on() then return end
  add(Profile.requests, tostring(name), ms, { name = tostring(name) })
end

-- One line of SQL, short: what the slowest queries show (no parameters).
local function shortSql(sql)
  local s = tostring(sql):gsub("%s+", " "):match("^%s*(.-)%s*$")
  return #s > 100 and (s:sub(1, 97) .. "...") or s
end

-- A query to the database (server/db.lua): the wait for its answer.
function Profile.query(res, sql, ms, failed)
  if not Profile.on() then return end
  res = tostring(res or "rlx")
  local e = add(Profile.db, res, ms, { resource = res, failed = 0 })
  if failed then e.failed = e.failed + 1 end
  -- The 10 slowest queries since the start (or the last reset).
  local list = Profile.slowest
  if #list < 10 or ms > list[#list].ms then
    list[#list + 1] = { resource = res, sql = shortSql(sql), ms = ms }
    table.sort(list, function(a, b) return a.ms > b.ms end)
    if #list > 10 then list[#list] = nil end
  end
  -- Slower than Config.Dev.slowQueryMs: said once a minute per query.
  local limit = Util.toNumber(cfg().slowQueryMs) or 250
  if limit > 0 and ms >= limit then
    local key = res .. "|" .. shortSql(sql)
    local t = now()
    if not Profile.warned[key] or t - Profile.warned[key] > 60000 then
      Profile.warned[key] = t
      lsmp.warn(("[RLX] slow query: %d ms for %s: %s (limit Config.Dev.slowQueryMs = %d)"):format(ms, res, shortSql(sql), limit))
    end
  end
end

local function sorted(map, resource)
  local list = {}
  for _, e in pairs(map) do
    if not resource or e.resource == resource then
      local copy = {}
      for k, v in pairs(e) do copy[k] = v end
      list[#list + 1] = copy
    end
  end
  table.sort(list, function(a, b)
    if a.ms ~= b.ms then return a.ms > b.ms end
    if a.count ~= b.count then return a.count > b.count end
    return tostring(a.resource or a.name) < tostring(b.resource or b.name)
  end)
  return list
end

-- Everything measured, heaviest first: RLX.GetProfile(resource?).
function Profile.data(resource)
  local slow = {}
  for _, q in ipairs(Profile.slowest) do
    if not resource or q.resource == resource then slow[#slow + 1] = { resource = q.resource, sql = q.sql, ms = q.ms } end
  end
  return {
    seconds = math.max(0, math.floor((now() - Profile.since) / 1000)),
    on = Profile.on(),
    calls = sorted(Profile.calls, resource),
    hooks = sorted(Profile.hooks, resource),
    database = sorted(Profile.db, resource),
    slowQueries = slow,
    requests = resource and {} or sorted(Profile.requests),
  }
end

local function duration(s)
  if s < 60 then return s .. " s" end
  if s < 3600 then return ("%d min %d s"):format(s // 60, s % 60) end
  return ("%d h %d min"):format(s // 3600, (s % 3600) // 60)
end

local function perMinute(count, seconds)
  local m = seconds / 60
  if m < 1 then return "" end
  return ("  %.0f/min"):format(count / m)
end

-- The console view: the 10 heaviest of each part, or all of one resource.
function Profile.lines(out, resource)
  local d = Profile.data(resource)
  local limit = resource and math.huge or 10
  out(("RLX profile%s: the last %s (rlx profile reset starts again)"):format(resource and (" of " .. resource) or "", duration(d.seconds)))
  if not d.on then out("  Off: Config.Dev.profile = false") return end
  local function part(title, list, row)
    if #list == 0 then return end
    out(title)
    for i, e in ipairs(list) do
      if i > limit then out(("  ... %d more (rlx profile <resource>)"):format(#list - limit)) break end
      out(row(e))
    end
  end
  part("What resources ask RLX (time spent in RLX for them):", d.calls, function(e)
    local time = e.waits and "waits for the player" or (("%d ms  max %d ms"):format(e.ms, e.max))
    return ("  %-18s %-26s %7d x  %s%s"):format(e.resource, e.name, e.count, time, perMinute(e.count, d.seconds))
  end)
  part("Hooks (time added to the action they watch):", d.hooks, function(e)
    return ("  %-18s %-26s %7d x  %d ms  max %d ms"):format(e.resource, e.name, e.count, e.ms, e.max)
  end)
  part("Database (time waiting for the answers):", d.database, function(e)
    return ("  %-18s %7d queries  %d ms  avg %.1f ms  max %d ms%s"):format(e.resource, e.count, e.ms, e.count > 0 and e.ms / e.count or 0, e.max,
      e.failed > 0 and ("  %d failed"):format(e.failed) or "")
  end)
  part("Slowest queries:", d.slowQueries, function(q) return ("  %5d ms  %-18s %s"):format(q.ms, q.resource, q.sql) end)
  part("Requests of the players:", d.requests, function(e)
    return ("  %-45s %7d x  %d ms  max %d ms%s"):format(e.name, e.count, e.ms, e.max, perMinute(e.count, d.seconds))
  end)
  if #d.calls + #d.hooks + #d.database + #d.requests == 0 then out("  Nothing measured yet.") end
  if not resource then out("  CPU per resource: the Profiler tab of LSAdmin.") end
end
