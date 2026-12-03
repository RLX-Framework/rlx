-- RLX: job menu (F6). Resources add
-- actions:
--
--   RLX.RegisterJobAction({
--     id = "cuff", label = "Menotter", description = "...",
--     job = "police" | { "police", "sheriff" } | { police = 2 } (minimum grade),
--     on duty only (default: true)
--     target = "player",      -- "player", "vehicle" ou nil (aucune cible)
--     reach for the target
--     order in the menu
--     key = "K",             -- optional default key; false: no key for this action
--   }, function(source, target) ... end)
--
-- Every action can also get a key: it appears in the game settings
-- (Esc > Settings > Key Bindings) only for the players of its job, without
-- a key until they choose one (or with `key`).
--
-- The client picks the target (closest player or vehicle); the server
-- checks everything again (job, grade, duty, distance) before calling the
-- resource. Hook "jobAction" { source, action, target } to refuse.

JobActions = { list = {} }

local function cleanJobs(v)
  if type(v) == "string" then return { [v] = 0 } end
  if type(v) ~= "table" then return nil end
  local out = {}
  for k, x in pairs(v) do
    if type(k) == "string" then out[k] = Util.toInt(x) or 0
    elseif type(x) == "string" then out[x] = 0 end
  end
  return next(out) and out or nil
end

function JobActions.register(def, resource)
  if type(def) ~= "table" or def.id == nil then return false, "invalid action" end
  local jobs = cleanJobs(def.job)
  if not jobs then return false, "job expected" end
  local target = def.target
  if target ~= nil and target ~= "player" and target ~= "vehicle" then return false, "target: player, vehicle or nil" end
  local key = tostring(resource) .. ":" .. tostring(def.id)
  JobActions.list[key] = {
    key = key, id = tostring(def.id), resource = resource,
    label = tostring(def.label or def.id):sub(1, 64),
    description = def.description and tostring(def.description):sub(1, 160) or nil,
    jobs = jobs, onDuty = def.onDuty ~= false, target = target,
    distance = math.min(Util.toNumber(def.distance) or 3.0, 15.0),
    order = Util.toInt(def.order) or 100,
    hotkey = def.key ~= false, defaultKey = type(def.key) == "string" and def.key:sub(1, 32) or nil,
  }
  JobActions.keysChanged()
  return true
end

function JobActions.unregister(id, resource)
  JobActions.list[tostring(resource) .. ":" .. tostring(id)] = nil
  JobActions.keysChanged()
  return true
end

function JobActions.unregisterResource(resource)
  for key, a in pairs(JobActions.list) do
    if a.resource == resource then JobActions.list[key] = nil end
  end
  JobActions.keysChanged()
end

local function allowed(P, a)
  local min = a.jobs[P.job]
  if min == nil or P.jobGrade < min then return false end
  -- Jobs without duty (duty = false in shared/jobs.lua) are always "on duty".
  local def = Registry.jobs[P.job]
  if a.onDuty and def and def.duty and not P.onDuty then return false end
  return true
end

-- The actions this player can do now.
function JobActions.forPlayer(src)
  local P = Players[src]
  if not P or P:isDead() then return {} end
  local out = {}
  for _, a in pairs(JobActions.list) do
    if allowed(P, a) then
      out[#out + 1] = { key = a.key, label = a.label, description = a.description, target = a.target, distance = a.distance, order = a.order }
    end
  end
  table.sort(out, function(x, y)
    if x.order ~= y.order then return x.order < y.order end
    return x.label < y.label
  end)
  return out
end

local function near(src, coords, dist)
  local ped = lsmp.getPlayerPed(src)
  local c = ped and lsmp.getEntityCoords(ped)
  return c ~= nil and coords ~= nil and Util.distance(c, coords) <= dist + 1.5
end

function JobActions.run(src, key, target)
  local P = Players[src]
  local a = JobActions.list[key]
  if not P or not a or P:isDead() or not allowed(P, a) then return false, E("job_action_denied") end
  if a.target == "player" then
    target = Util.toInt(target)
    if not target or target == src or not Players[target] then return false, E("nobody_near") end
    if lsmp.getPlayerDimension(target) ~= lsmp.getPlayerDimension(src) then return false, E("nobody_near") end
    local tp = lsmp.getPlayerPed(target)
    if not near(src, tp and lsmp.getEntityCoords(tp), a.distance) then return false, E("nobody_near") end
  elseif a.target == "vehicle" then
    target = Util.toInt(target)
    if not target or not lsmp.entityExists(target) or lsmp.getEntityType(target) ~= "vehicle" then return false, E("no_vehicle") end
    if not near(src, lsmp.getEntityCoords(target), a.distance) then return false, E("no_vehicle") end
  else
    target = nil
  end
  local data, why = Hooks.run("jobAction", { source = src, action = a.key, target = target }, { "action", "target" })
  if not data then return false, why or E("job_action_denied") end
  lsmp.emit("rlx:jobAction:" .. a.key, src, target)
  lsmp.emit("rlx:jobActionUsed", src, a.key, target)
  return true
end

---------------------------------------------------------------------------
-- Keys of the job actions (client/jobmenu.lua): each player's client
-- declares those of its job only.
---------------------------------------------------------------------------

-- The group of a key in the settings: the job's name, or "Jobs" for several jobs.
local function groupOf(a)
  local first, n = nil, 0
  for name in pairs(a.jobs) do first = name; n = n + 1 end
  local def = n == 1 and Registry.jobs[first]
  return def and def.label or nil
end

function JobActions.keyList()
  local out = {}
  for _, a in pairs(JobActions.list) do
    if a.hotkey then
      out[#out + 1] = { key = a.key, label = a.label, jobs = a.jobs, target = a.target, distance = a.distance,
        default = a.defaultKey, group = groupOf(a), order = a.order }
    end
  end
  table.sort(out, function(x, y) if x.order ~= y.order then return x.order < y.order end return x.key < y.key end)
  return out
end

-- Several registrations in a row: one message to the clients.
local pushing = false
function JobActions.keysChanged()
  if pushing then return end
  pushing = true
  setTimeout(function()
    pushing = false
    lsmp.emitAllClients("rlx:jobKeys", JobActions.keyList())
  end, 1000)
end

lsmp.onCall("rlx:jobKeys", function() return JobActions.keyList() end)