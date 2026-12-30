-- RLX: registries of jobs, gangs, items and accounts.
--
-- Filled at start from shared/jobs.lua, shared/items.lua and
-- Config.Accounts, then extendable while running by any resource
-- (RLX.RegisterJob, RLX.RegisterItem...). Every change is sent to the
-- connected players and announced by the local event "rlx:registryChanged".

Registry = { jobs = {}, gangs = {}, items = {}, accounts = {}, accountOrder = {}, usable = {} }

local function cleanGrades(kind, name, grades)
  if type(grades) ~= "table" or #grades == 0 then
    return nil, kind .. " " .. name .. ": at least one grade expected"
  end
  local byGrade, list = {}, {}
  for i, g in ipairs(grades) do
    if type(g) ~= "table" then return nil, kind .. " " .. name .. ": invalid grade " .. i end
    local n = Util.toInt(g.grade) or (i - 1)
    if byGrade[n] then return nil, kind .. " " .. name .. " : grade " .. n .. " en double" end
    local entry = {
      grade = n,
      name = tostring(g.name or ("grade" .. n)),
      label = tostring(g.label or g.name or n),
      salary = math.max(0, Util.toInt(g.salary) or 0),
      isBoss = g.isBoss == true,
    }
    byGrade[n] = entry
    list[#list + 1] = entry
  end
  table.sort(list, function(a, b) return a.grade < b.grade end)
  return byGrade, list
end

local function addGroup(store, kind, name, def)
  Util.localizeTree(def)
  if not Util.isName(name) then return false, kind .. ": invalid name " .. tostring(name) end
  if type(def) ~= "table" then return false, kind .. " " .. name .. ": definition expected" end
  local byGrade, list = cleanGrades(kind, name, def.grades)
  if not byGrade then return false, list end
  store[name] = {
    name = name,
    label = tostring(def.label or name),
    type = def.type and tostring(def.type) or nil,
    duty = def.duty ~= false,
    defaultDuty = def.defaultDuty == true,
    society = def.society == true,
    grades = byGrade,
    gradeList = list,
    extra = type(def.extra) == "table" and def.extra or nil,
  }
  return true
end

function Registry.addJob(name, def) return addGroup(Registry.jobs, "job", name, def) end
function Registry.addGang(name, def) return addGroup(Registry.gangs, "gang", name, def) end

function Registry.addItem(name, def)
  Util.localizeTree(def)
  if not Util.isName(name) then return false, "item: invalid name " .. tostring(name) end
  if type(def) ~= "table" then return false, "definition expected: item " .. name end
  Registry.items[name] = {
    name = name,
    label = tostring(def.label or name),
    weight = math.max(0, Util.toInt(def.weight) or 0),
    unique = def.unique == true,
    usable = def.usable == true,
    close = def.close == true,
    description = def.description and tostring(def.description) or nil,
    image = def.image and tostring(def.image) or nil,
    icon = type(def.icon) == "string" and def.icon:match("^[%w_]+$") and def.icon or nil,
    weapon = def.weapon == true or nil,
    extra = type(def.extra) == "table" and def.extra or nil,
  }
  return true
end

function Registry.addAccount(def)
  Util.localizeTree(def)
  if type(def) ~= "table" or not Util.isName(def.name) then return false, "account: invalid name" end
  if not Registry.accounts[def.name] then
    Registry.accountOrder[#Registry.accountOrder + 1] = def.name
  end
  Registry.accounts[def.name] = {
    name = def.name,
    label = tostring(def.label or def.name),
    starting = math.max(0, Util.toInt(def.starting) or 0),
    hud = (def.hud == "wallet" or def.hud == "bank") and def.hud or nil,
    allowNegative = def.allowNegative == true,
    -- The account is an item carried (cash): its balance = how many the player holds.
    item = type(def.item) == "string" and def.item:match("^[%w_]+$") and def.item or nil,
  }
  return true
end

-- Statuses (hunger, thirst...): kept in the character's metadata.
Registry.statuses = {}
function Registry.addStatus(name, def)
  Util.localizeTree(def)
  if not Util.isName(name) then return false, "status: invalid name " .. tostring(name) end
  if type(def) ~= "table" then return false, "definition expected: status " .. name end
  local min, max = Util.toNumber(def.min) or 0, Util.toNumber(def.max) or 100
  if max <= min then return false, "invalid status range: " .. name .. ": max must be above min" end
  Registry.statuses[name] = {
    name = name,
    label = tostring(def.label or name),
    min = min, max = max,
    default = math.max(min, math.min(max, Util.toNumber(def.default) or max)),
    decay = Util.toNumber(def.decay) or 0,
    damage = math.max(0, Util.toInt(def.damage) or 0),
    color = def.color and tostring(def.color) or "#ffffff",
    hud = def.hud ~= false,
    inverse = def.inverse == true,
  }
  return true
end

-- Permits and licenses.
Registry.licenses = {}
function Registry.addLicense(name, label)
  label = Util.tr(label)
  if not Util.isName(name) then return false, "license: invalid name " .. tostring(name) end
  Registry.licenses[name] = tostring(label or name)
  return true
end

-- Shape sent to players and other resources (text keys only).
function Registry.groupPublic(g)
  if not g then return nil end
  return { name = g.name, label = g.label, type = g.type, duty = g.duty, defaultDuty = g.defaultDuty, society = g.society, grades = g.gradeList, extra = g.extra }
end

function Registry.shared()
  local jobs, gangs = {}, {}
  for name, j in pairs(Registry.jobs) do jobs[name] = Registry.groupPublic(j) end
  for name, g in pairs(Registry.gangs) do gangs[name] = Registry.groupPublic(g) end
  local accounts = {}
  for i, name in ipairs(Registry.accountOrder) do
    local a = Registry.accounts[name]
    accounts[i] = { name = a.name, label = a.label, hud = a.hud }
  end
  return { jobs = jobs, gangs = gangs, items = Registry.items, accounts = accounts, statuses = Registry.statuses, licenses = Registry.licenses }
end

-- Tell everyone a registry changed (grouped over a moment).
local pending = false
function Registry.changed(kind, name)
  lsmp.emit("rlx:registryChanged", kind, name)
  if pending then return end
  pending = true
  setTimeout(function()
    pending = false
    lsmp.emitAllClients("rlx:shared", Registry.shared())
  end, 200)
end

-- Loading the configuration.
function Registry.load()
  for _, a in ipairs(Config.Accounts) do
    local ok, err = Registry.addAccount(a)
    if not ok then lsmp.warn("[RLX] " .. err) end
  end
  for name, def in pairs(Jobs) do
    local ok, err = Registry.addJob(name, def)
    if not ok then lsmp.warn("[RLX] " .. err) end
  end
  for name, def in pairs(Gangs) do
    local ok, err = Registry.addGang(name, def)
    if not ok then lsmp.warn("[RLX] " .. err) end
  end
  for name, def in pairs(Items) do
    local ok, err = Registry.addItem(name, def)
    if not ok then lsmp.warn("[RLX] " .. err) end
  end
  if Modules.on("status") then
    for name, def in pairs(Config.Status.list) do
      local ok, err = Registry.addStatus(name, def)
      if not ok then lsmp.warn("[RLX] " .. err) end
    end
  end
  for name, label in pairs(Config.Licenses) do Registry.addLicense(name, label) end
  if not Registry.jobs[Config.DefaultJob.name] then
    lsmp.error("[RLX] Config.DefaultJob: unknown job " .. tostring(Config.DefaultJob.name))
  end
  if not Registry.gangs[Config.DefaultGang.name] then
    lsmp.error("[RLX] Config.DefaultGang: unknown gang " .. tostring(Config.DefaultGang.name))
  end
  -- From now on, settings from LS:MP that change a list register it again (shared/opconfig.lua).
  Registry.loaded = true
  OpConfig.loaded()
end
