-- RLX Admin (server): data and actions of the staff panel (F9). Actions that
-- an RLX command already does run that command (lsmp.executeCommand): same
-- checks, same permission, same log. The others check their own permission
-- (rlx.admin.<name>).
--
-- A caller is a "ctx": { src = player id, name, can = function(permission) }.

-- What this resource may change (rlx rights in the console).
RLX.DeclareRights({
  players = "Staff tools: position, instance, invincibility.",
  staff = "Reports, spectating, the panels of the staff menu.",
})

-- The tickets of the core (RLX.ReplyReport...) came with 0.32.0.
RLX.Require("0.32.0")

T = RLX.Translator(Locales)
Admin = {}
local C = AdminConfig

-- Seconds since 1970 (LS:MP clock; os.time if missing).
local function now()
  local ok, ms = pcall(function() return lsmp.nowMs() end)
  if ok and math.type(ms) == "integer" then return ms // 1000 end
  return os.time()
end
Admin.now = now
local startedAt = now()

local OWN_PERMS = { "ban", "unban", "warn", "message", "god", "names", "reports", "screen", "notes", "journal", "all", "dev" }
pcall(lsmp.perms.declare, "rlx.admin", T("perm_menu"))
for _, p in ipairs(OWN_PERMS) do pcall(lsmp.perms.declare, "rlx.admin." .. p, T("perm_" .. p)) end

local function has(src, perm)
  local ok, yes = pcall(lsmp.perms.has, src, perm)
  return ok and yes == true
end

local function lsmpFn(name)
  local ok, f = pcall(function() return lsmp[name] end)
  return ok and type(f) == "function" and f or nil
end

-- "Name [id]" of a player.
local function who(src)
  local x = RLX.GetPlayer(src)
  return ("%s [%s]"):format(x and x.name or tostring(lsmp.getPlayerName(src) or "?"), tostring(src))
end
Admin.who = who

-- The caller of the game: their permissions are read live.
function Admin.gameCtx(src)
  return { src = src, name = who(src), can = function(perm) return has(src, perm) end }
end

---------------------------------------------------------------------------
-- Journal (last actions) and history of each LS:MP account
---------------------------------------------------------------------------

local journal = {}
do
  local ok, saved = pcall(lsmp.storage.get, "journal")
  if ok and type(saved) == "table" then journal = saved end
end
local journalDirty = false
setInterval(function()
  if journalDirty then journalDirty = false; pcall(lsmp.storage.set, "journal", journal) end
end, 10000)

function Admin.journal(ctx, action, detail)
  table.insert(journal, 1, { at = now(), by = ctx and ctx.name or "console", action = action, detail = detail })
  while #journal > (C.journalSize or 300) do table.remove(journal) end
  journalDirty = true
  RLX.Log("admin", action, (ctx and ctx.name or "console") .. (detail and (" — " .. detail) or ""), "warning")
end

-- History of an account: warnings, kicks, bans, jails, notes (kept by account).
local function historyKey(lsmpId) return "h:" .. tostring(lsmpId) end

function Admin.history(lsmpId)
  if not lsmpId then return {} end
  local ok, h = pcall(lsmp.storage.get, historyKey(lsmpId))
  return ok and type(h) == "table" and h or {}
end

function Admin.addHistory(lsmpId, entry)
  if not lsmpId then return end
  local h = Admin.history(lsmpId)
  entry.at = entry.at or now()
  table.insert(h, 1, entry)
  while #h > 60 do table.remove(h) end
  pcall(lsmp.storage.set, historyKey(lsmpId), h)
end

-- Bans made from the panel (LS:MP has no ban list for scripts): shown in Sanctions.
local function bans()
  local ok, b = pcall(lsmp.storage.get, "bans")
  b = ok and type(b) == "table" and b or {}
  local t, out, changed = now(), {}, false
  for _, x in ipairs(b) do
    if not x["until"] or x["until"] > t then out[#out + 1] = x else changed = true end
  end
  if changed then pcall(lsmp.storage.set, "bans", out) end
  return out
end
Admin.bans = bans

---------------------------------------------------------------------------
-- Permissions of the actions
---------------------------------------------------------------------------

-- Action -> the RLX command it runs (its permission: rlx.command.<cmd>).
local COMMANDS = {
  ["goto"] = "goto", bring = "bring", revive = "revive", heal = "heal", feed = "feed", kill = "kill", freeze = "freeze",
  kick = "kick", setjob = "setjob", setgang = "setgang", giveitem = "giveitem", removeitem = "removeitem",
  givemoney = "giveaccountmoney", setmoney = "setaccountmoney", giveweapon = "giveweapon", clearweapons = "clearweapons",
  clearinventory = "clearinventory", givelicense = "givelicense", removelicense = "removelicense", givecar = "givecar",
  jail = "jail", unjail = "unjail", tpm = "tpm", tp = "tp", noclip = "noclip", car = "car", fix = "fix", dv = "dv",
  weather = "weather", time = "time", announce = "announce", save = "save", season = "season", snow = "snow",
  rights = "rlx",
}
-- Actions of this resource: their permission.
local OWN = {
  ban = "rlx.admin.ban", unban = "rlx.admin.unban", warn = "rlx.admin.warn", message = "rlx.admin.message",
  god = "rlx.admin.god", names = "rlx.admin.names", blips = "rlx.admin.names", reports = "rlx.admin.reports",
  spectate = "rlx.admin.screen", note = "rlx.admin.notes", journal = "rlx.admin.journal",
  -- Everyone at once.
  reviveall = "rlx.admin.all", healall = "rlx.admin.all", feedall = "rlx.admin.all", kickall = "rlx.admin.all",
  -- Developer tools (Dev tab).
  devinfo = "rlx.admin.dev", clearzone = "rlx.admin.dev", spawnped = "rlx.admin.dev", removeped = "rlx.admin.dev",
  spawnprop = "rlx.admin.dev", removeprop = "rlx.admin.dev", removeobject = "rlx.admin.dev", gotoobject = "rlx.admin.dev", effect = "rlx.admin.dev", bigmessage = "rlx.admin.dev",
  profilereset = "rlx.admin.dev",
}

local function allowed(ctx, action)
  if OWN[action] then return ctx.can(OWN[action]) end
  local cmd = COMMANDS[action]
  return cmd ~= nil and ctx.can("rlx.command." .. cmd)
end

function Admin.perms(ctx)
  local out = {}
  for action in pairs(COMMANDS) do out[action] = allowed(ctx, action) end
  for action in pairs(OWN) do out[action] = allowed(ctx, action) end
  return out
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

local function round(n) return math.floor(n * 100 + 0.5) / 100 end

function Admin.playerList()
  local loaded = {}
  for _, p in ipairs(RLX.GetPlayers() or {}) do loaded[p.source] = p end
  local out = {}
  for _, id in ipairs(lsmp.getPlayers()) do
    local p = loaded[id]
    local x = p and RLX.GetPlayer(id)
    local job = p and RLX.GetJob(p.job)
    out[#out + 1] = {
      id = id, account = tostring(lsmp.getPlayerName(id) or "?"),
      name = p and p.name or nil, citizenid = p and p.citizenid or nil,
      job = job and job.label or (p and p.job) or nil,
      onDuty = x and x.job.onDuty or nil, dead = x and x.isDead() == true or nil,
      afk = p and RLX.IsPlayerAfk(id) == true or nil, staff = has(id, "rlx.admin") or nil,
    }
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

function Admin.details(id)
  local x = RLX.GetPlayer(id)
  local lsmpId = lsmp.getPlayerLsmpId(id)
  local d = { id = id, account = tostring(lsmp.getPlayerName(id) or "?"), lsmpId = lsmpId, dimension = lsmp.getPlayerDimension(id) }
  local c = RLX.GetPlayerCoords(id)
  if c then d.coords = { x = round(c.x), y = round(c.y), z = round(c.z) } end
  local okP, ping = pcall(function() return lsmp.getPlayerPing and lsmp.getPlayerPing(id) end)
  if okP and tonumber(ping) then d.ping = math.floor(ping) end
  d.history = Admin.history(lsmpId)
  d.afk = RLX.IsPlayerAfk(id) == true
  if not x then return d end
  local pt = RLX.GetPlayerPlaytime(id)
  if pt then d.playtime, d.session = pt.total, pt.session end
  d.holding = #(RLX.GetAttachedObjects(id) or {})
  d.name, d.citizenid, d.dob, d.sex = x.name, x.citizenid, x.dob, x.sex
  d.job = { name = x.job.name, label = x.job.label, grade = x.job.grade, gradeLabel = x.job.grade_label, onDuty = x.job.onDuty }
  d.gang = { name = x.gang.name, label = x.gang.label, grade = x.gang.grade, gradeLabel = x.gang.grade_label }
  d.dead = x.isDead() == true
  d.accounts = {}
  for _, a in ipairs(x.getAccounts() or {}) do d.accounts[#d.accounts + 1] = { name = a.name, label = a.label, money = a.money } end
  d.inventory = {}
  for _, it in ipairs(x.getInventory() or {}) do d.inventory[#d.inventory + 1] = { name = it.name, label = it.label, count = it.count } end
  d.weapons = {}
  for _, w in ipairs(x.getLoadout() or {}) do d.weapons[#d.weapons + 1] = { name = w.name, ammo = w.ammo } end
  d.licenses = {}
  for _, l in ipairs(x.getLicenses() or {}) do d.licenses[#d.licenses + 1] = { name = l.name, label = l.label } end
  local ok, jail = pcall(lsmp.call, "rlx_police:jailTime", id)
  if ok and tonumber(jail) then d.jail = math.floor(jail) end
  return d
end

local listsCache = nil
function Admin.lists()
  if listsCache then return listsCache end
  local function groups(all)
    local out = {}
    for name, j in pairs(all or {}) do
      local grades = {}
      for _, g in pairs(j.grades or {}) do grades[#grades + 1] = { grade = g.grade, label = g.label } end
      table.sort(grades, function(a, b) return a.grade < b.grade end)
      out[#out + 1] = { name = name, label = j.label, grades = grades }
    end
    table.sort(out, function(a, b) return tostring(a.label) < tostring(b.label) end)
    return out
  end
  local items = {}
  for name, it in pairs(RLX.GetItems() or {}) do items[#items + 1] = { name = name, label = it.label } end
  table.sort(items, function(a, b) return tostring(a.label) < tostring(b.label) end)
  local accounts = {}
  for k, a in pairs(RLX.GetAccounts() or {}) do
    if type(a) == "table" then accounts[#accounts + 1] = { name = a.name or k, label = a.label or a.name or k } end
  end
  table.sort(accounts, function(a, b) return tostring(a.name) < tostring(b.name) end)
  local licenses = {}
  for name, l in pairs(RLX.GetLicenses() or {}) do licenses[#licenses + 1] = { name = name, label = type(l) == "table" and l.label or tostring(l) } end
  table.sort(licenses, function(a, b) return tostring(a.label) < tostring(b.label) end)
  listsCache = {
    jobs = groups(RLX.GetJobs()), gangs = groups(RLX.GetGangs()), items = items, accounts = accounts, licenses = licenses,
    weathers = C.weathers, seasons = RLX.GetSeasons and RLX.GetSeasons() or {}, banHours = C.banHours, jailMinutes = C.jailMinutes, vehicles = C.vehicles,
    pedModels = C.pedModels, scenarios = C.scenarios, effects = C.effects,
  }
  return listsCache
end
-- Jobs, items... added while the server runs: the lists are made again.
for _, ev in ipairs({ "rlx:registryChanged", "rlx:jobRegistered", "rlx:itemRegistered" }) do lsmp.on(ev, function() listsCache = nil end) end
setInterval(function() listsCache = nil end, 60000)

function Admin.stats()
  local players = lsmp.getPlayers()
  local loaded, onDuty, dead = 0, 0, 0
  for _, id in ipairs(players) do
    local x = RLX.GetPlayer(id)
    if x then
      loaded = loaded + 1
      if x.job.onDuty and x.job.name ~= "unemployed" then onDuty = onDuty + 1 end
      if x.isDead() then dead = dead + 1 end
    end
  end
  local v = RLX.GetVersion() or {}
  local open = 0
  for _, r in ipairs(Admin.reportList()) do if not r.takenBy then open = open + 1 end end
  local staff, afk = {}, 0
  for _, id in ipairs(players) do
    if has(id, "rlx.admin") then staff[#staff + 1] = who(id) end
    if RLX.IsPlayerAfk(id) then afk = afk + 1 end
  end
  return { players = #players, loaded = loaded, onDuty = onDuty, dead = dead, afk = afk, staff = staff, uptime = now() - startedAt,
    version = v.framework, reports = open, bans = #bans() }
end

-- Dev tab: resources, what RLX holds, entities of the server.
function Admin.devData()
  -- Routes running and objects held, over the players online.
  local routes, held = 0, 0
  for _, p in ipairs(RLX.GetPlayers() or {}) do
    if RLX.GetRoute(p.source) then routes = routes + 1 end
    held = held + #(RLX.GetAttachedObjects(p.source) or {})
  end
  local resources = {}
  for _, r in ipairs(lsmp.getResources() or {}) do resources[#resources + 1] = { name = r.name, state = r.state } end
  local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
  local entities = { vehicle = 0, ped = 0, object = 0 }
  local ok, list = pcall(lsmp.getEntities)
  if ok and type(list) == "table" then
    for _, e in ipairs(list) do
      local okT, kind = pcall(lsmp.getEntityType, e)
      kind = okT and kind or "object"
      entities[kind] = (entities[kind] or 0) + 1
    end
  end
  local okM, mem = pcall(function() return collectgarbage("count") end)
  -- Living objects (RLX.DefineObject): the kinds and how many of each.
  local kinds, objects = RLX.GetObjectTypes() or {}, 0
  for _, k in ipairs(kinds) do objects = objects + (k.count or 0) end
  -- Where RLX's time goes (rlx profile): the heaviest of each part.
  local p = RLX.GetProfile() or {}
  local function top(list, n)
    local out = {}
    for i = 1, math.min(n, #(list or {})) do out[i] = list[i] end
    return out
  end
  -- What each resource may change (rlx rights): its declared rights, those it uses, and your answers.
  local view = RLX.GetRights() or {}
  local rights = { mode = view.mode, resources = {} }
  for _, r in ipairs(view.resources or {}) do
    local list = {}
    for _, x in ipairs(r.rights or {}) do
      if x.declared or x.calls > 0 or x.answer ~= nil then list[#list + 1] = { name = x.name, reason = x.reason, allowed = x.allowed, why = x.why, calls = x.calls } end
    end
    if #list > 0 then rights.resources[#rights.resources + 1] = { name = r.name, known = r.known, declared = r.declared, rights = list } end
  end
  local profile = {
    seconds = p.seconds or 0, on = p.on ~= false,
    calls = top(p.calls, 6), hooks = top(p.hooks, 4), database = top(p.database, 4), slowest = (p.slowQueries or {})[1],
  }
  return {
    resources = resources, entities = entities, objectTypes = kinds, profile = profile, rights = rights,
    rlx = {
      props = #(RLX.GetProps() or {}), peds = #(RLX.GetPeds() or {}), screens = count(RLX.GetScreens()),
      decals = count(RLX.GetDecals()), jobs = count(RLX.GetJobs()), items = count(RLX.GetItems()),
      routes = routes, held = held, objects = objects,
    },
    memory = okM and math.floor(mem) or nil,
  }
end

---------------------------------------------------------------------------
-- Reports: tickets of the core (RLX.CreateReport, /report). The panel shows
-- them and answers through RLX.ClaimReport, RLX.ReplyReport, RLX.CloseReport.
---------------------------------------------------------------------------

local function staffWith(perm)
  local out = {}
  for _, id in ipairs(lsmp.getPlayers()) do if has(id, perm) then out[#out + 1] = id end end
  return out
end

-- A ticket as the panel shows it.
local function forPanel(r)
  local author = r.author or {}
  return {
    id = r.id, category = r.category, categoryLabel = r.categoryLabel, status = r.status,
    name = author.name or "?", source = author.source, left = author.account ~= nil and author.account ~= "" and author.source == nil or nil,
    message = r.message, at = math.floor((tonumber(r.created) or 0) / 1000),
    takenBy = r.staff and r.staff.name or nil, target = r.target and r.target.name or nil, targetSource = r.target and r.target.source or nil,
    messages = r.messages or {},
  }
end

-- The open tickets this staff member may handle (all of them without a caller).
function Admin.reportList(ctx)
  local out = {}
  for _, r in ipairs(RLX.GetReports({ source = ctx and ctx.src or nil }) or {}) do out[#out + 1] = forPanel(r) end
  return out
end

local function pushReports()
  for _, id in ipairs(staffWith("rlx.admin")) do
    lsmp.emitClient(id, "rlx_admin:reports", Admin.reportList(Admin.gameCtx(id)))
  end
end
RLX.On("reportCreated", function() pushReports() end)
RLX.On("reportUpdated", function() pushReports() end)

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

-- Arguments come from a page: only numbers and short texts get through.
local function int(v, min, max)
  v = math.tointeger(tonumber(v) and math.floor(tonumber(v)))
  if not v or (min and v < min) or (max and v > max) then return nil end
  return v
end
local function num(v) v = tonumber(v); return v and v == v and v > -100000 and v < 100000 and v or nil end
local function word(v) return type(v) == "string" and v:match("^[%w_%-%.:]+$") and #v <= 64 and v or nil end
local function text(v, max)
  if type(v) ~= "string" then return nil end
  local s = v:gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return s:sub(1, max or 200)
end
Admin.text = text

-- action -> the command line, from the panel's arguments (nil: invalid).
local function idLine(cmd) return function(a) local id = int(a.id, 0); return id and (cmd .. " " .. id) end end
local LINES = {
  ["goto"] = idLine("goto"), bring = idLine("bring"), revive = idLine("revive"), heal = idLine("heal"), feed = idLine("feed"),
  kill = idLine("kill"), freeze = idLine("freeze"), clearinventory = idLine("clearinventory"), clearweapons = idLine("clearweapons"),
  unjail = idLine("unjail"),
  rights = function(a)
    local op, res, right = word(a.op), word(a.resource), word(a.right)
    return (op == "accept" or op == "refuse" or op == "reset") and res and right and ("rlx rights %s %s %s"):format(op, res, right)
  end,
  kick = function(a) local id = int(a.id, 0); return id and ("kick %d %s"):format(id, text(a.reason, 120) or "-") end,
  setjob = function(a) local id, job, g = int(a.id, 0), word(a.job), int(a.grade, 0); return id and job and g and ("setjob %d %s %d"):format(id, job, g) end,
  setgang = function(a) local id, gang, g = int(a.id, 0), word(a.gang), int(a.grade, 0); return id and gang and g and ("setgang %d %s %d"):format(id, gang, g) end,
  giveitem = function(a) local id, item, n = int(a.id, 0), word(a.item), int(a.count, 1, 10000); return id and item and n and ("giveitem %d %s %d"):format(id, item, n) end,
  removeitem = function(a) local id, item, n = int(a.id, 0), word(a.item), int(a.count, 1, 10000); return id and item and n and ("removeitem %d %s %d"):format(id, item, n) end,
  givemoney = function(a) local id, acc, n = int(a.id, 0), word(a.account), int(a.amount, 1, 100000000); return id and acc and n and ("giveaccountmoney %d %s %d"):format(id, acc, n) end,
  setmoney = function(a) local id, acc, n = int(a.id, 0), word(a.account), int(a.amount, 0, 1000000000); return id and acc and n and ("setaccountmoney %d %s %d"):format(id, acc, n) end,
  giveweapon = function(a) local id, w, n = int(a.id, 0), word(a.weapon), int(a.ammo, 0, 9999); return id and w and ("giveweapon %d %s %d"):format(id, w, n or 120) end,
  givelicense = function(a) local id, l = int(a.id, 0), word(a.license); return id and l and ("givelicense %d %s"):format(id, l) end,
  removelicense = function(a) local id, l = int(a.id, 0), word(a.license); return id and l and ("removelicense %d %s"):format(id, l) end,
  givecar = function(a) local id, m = int(a.id, 0), word(a.model); return id and m and ("givecar %d %s"):format(id, m:lower()) end,
  jail = function(a) local id, m = int(a.id, 0), int(a.minutes, 1, 1440); return id and m and ("jail %d %d %s"):format(id, m, text(a.reason, 80) or "-") end,
  tpm = function() return "tpm" end,
  tp = function(a) local x, y, z = num(a.x), num(a.y), num(a.z); return x and y and z and ("tp %.2f %.2f %.2f"):format(x, y, z) end,
  noclip = function() return "noclip" end,
  fix = function() return "fix" end,
  dv = function() return "dv" end,
  save = function() return "save" end,
  car = function(a) local m = word(a.model); return m and ("car " .. m:lower()) end,
  weather = function(a) local w = word(a.weather); return w and ("weather " .. w) end,
  season = function(a) local s = word(a.season); return s and ("season " .. s:lower()) end,
  snow = function(a)
    if a.op == "on" or a.op == "off" then return "snow " .. a.op end
    if a.op == "clear" then return "snow clear" end
    local cm = int(a.depth, 3, 80)
    return a.op == "depth" and cm and ("snow depth " .. cm)
  end,
  time = function(a)
    if a.op == "freeze" or a.op == "play" or a.op == "auto" then return "time " .. a.op end
    local h, m = int(a.hour, 0, 23), int(a.minute or 0, 0, 59)
    return h and m and ("time %d %d"):format(h, m)
  end,
  announce = function(a) local t = text(a.text, 200); return t and t ~= "" and ("announce " .. t) end,
}

-- What the journal says of an action.
local function describe(action, a)
  local target = int(a.id, 0)
  local parts = {}
  if target and lsmp.playerExists(target) then parts[#parts + 1] = who(target) end
  for _, k in ipairs({ "job", "gang", "grade", "item", "count", "account", "amount", "weapon", "license", "model", "minutes", "hours", "weather", "season", "depth", "hour", "op", "resource", "right", "reason", "message", "text" }) do
    if a[k] ~= nil and a[k] ~= "" then parts[#parts + 1] = k .. "=" .. tostring(a[k]):sub(1, 80) end
  end
  return table.concat(parts, ", ")
end

local god = {}
local devPeds = 0

-- An RLX command for every player in game (revive, heal, feed): run by the staff member.
function Admin.forAll(ctx, cmd)
  local n = 0
  for _, p in ipairs(RLX.GetPlayers() or {}) do
    if lsmp.executeCommand(ctx.src, cmd .. " " .. p.source) == "ok" then n = n + 1 end
  end
  return true, T("all_done", n)
end

local OWN_RUN = {
  ban = function(ctx, a)
    local id, hours = int(a.id, 0), int(a.hours, 0, 87600)
    if not id or not hours or not lsmp.playerExists(id) then return false, T("bad_args") end
    local ban = lsmpFn("banPlayer")
    if not ban then return false, T("no_ban") end
    local reason = text(a.reason, 120)
    if not reason or reason == "" then reason = "-" end
    local target, lsmpId, account = who(id), lsmp.getPlayerLsmpId(id), tostring(lsmp.getPlayerName(id) or "?")
    local res = ban(id, { reason = reason, durationMs = hours > 0 and hours * 3600000 or nil })
    if not res then return false, tostring(lsmp.getLastError() or "?") end
    local untilAt = hours > 0 and (now() + hours * 3600) or nil
    if lsmpId then
      local list = bans()
      list[#list + 1] = { lsmpId = lsmpId, account = account, name = target, reason = reason, by = ctx.name, at = now(), ["until"] = untilAt }
      pcall(lsmp.storage.set, "bans", list)
    end
    Admin.addHistory(lsmpId, { kind = "ban", text = reason, by = ctx.name, ["until"] = untilAt })
    return true, T("banned", target)
  end,
  unban = function(ctx, a)
    local account = int(a.account, 1)
    local remove = lsmpFn("removeBan")
    if not account then return false, T("bad_args") end
    if not remove then return false, T("no_ban") end
    local done = remove("lsmp", account)
    local list, kept = bans(), {}
    for _, b in ipairs(list) do if tostring(b.lsmpId) ~= tostring(account) then kept[#kept + 1] = b end end
    if #kept ~= #list then pcall(lsmp.storage.set, "bans", kept); done = true end
    if not done then return false, T("unban_none") end
    Admin.addHistory(account, { kind = "unban", text = "-", by = ctx.name })
    return true, T("unbanned", account)
  end,
  warn = function(ctx, a)
    local id, msg = int(a.id, 0), text(a.message, 200)
    if not id or not msg or msg == "" or not lsmp.playerExists(id) then return false, T("bad_args") end
    RLX.Notify(id, T("warned", msg), "error", 15000)
    Admin.addHistory(lsmp.getPlayerLsmpId(id), { kind = "warn", text = msg, by = ctx.name })
    return true, T("warn_sent")
  end,
  message = function(ctx, a)
    local id, msg = int(a.id, 0), text(a.message, 200)
    if not id or not msg or msg == "" or not lsmp.playerExists(id) then return false, T("bad_args") end
    RLX.Notify(id, T("staff_message", msg), "info", 12000)
    return true, T("message_sent")
  end,
  note = function(ctx, a)
    local id, msg = int(a.id, 0), text(a.text, 300)
    if not id or not msg or msg == "" or not lsmp.playerExists(id) then return false, T("bad_args") end
    Admin.addHistory(lsmp.getPlayerLsmpId(id), { kind = "note", text = msg, by = ctx.name })
    return true, T("note_saved")
  end,
  god = function(ctx)
    local src = ctx.src
    god[src] = not god[src] or nil
    RLX.SetPlayerInvincible(src, god[src] == true)
    return true, god[src] and T("god_on") or T("god_off"), { god = god[src] == true }
  end,
  names = function() return true, nil, { toggle = "names" } end,
  blips = function() return true, nil, { toggle = "blips" } end,
  spectate = function(ctx, a)
    local id = int(a.id, 0)
    if not id or not lsmp.playerExists(id) then return false, T("gone") end
    if id == ctx.src then return false, T("spectate_self") end
    local ok, err = RLX.SpectatePlayer(ctx.src, id)
    if not ok then return false, tostring(err or "?") end
    return true, T("spectate_on", who(id))
  end,
  reports = function(ctx, a)
    local id = int(a.report, 1)
    if not id then return false, T("report_gone") end
    local ok, err
    if a.op == "take" then ok, err = RLX.ClaimReport(id, ctx.src)
    elseif a.op == "reply" then ok, err = RLX.ReplyReport(id, ctx.src, text(a.text, 500))
    elseif a.op == "close" then ok, err = RLX.CloseReport(id, ctx.src, text(a.note, 300))
    else return false, T("bad_args") end
    if not ok then return false, tostring(err or T("report_gone")) end
    return true, nil
  end,
  journal = function() return true, nil, { journal = journal } end,
  -- Everyone at once (the staff member's own command runs for each player).
  reviveall = function(ctx) return Admin.forAll(ctx, "revive") end,
  healall = function(ctx) return Admin.forAll(ctx, "heal") end,
  feedall = function(ctx) return Admin.forAll(ctx, "feed") end,
  kickall = function(ctx, a)
    local reason = text(a.reason, 120)
    if not reason or reason == "" then reason = T("kickall_reason") end
    local n = 0
    for _, id in ipairs(lsmp.getPlayers()) do
      if id ~= ctx.src and not has(id, "rlx.admin") then lsmp.kickPlayer(id, reason); n = n + 1 end
    end
    return true, T("all_done", n)
  end,
  -- Dev tools.
  devinfo = function() return true, nil, { toggle = "devinfo" } end,
  clearzone = function(ctx, a)
    local r = math.max(5, math.min(int(a.radius, 1, 500) or 50, 500))
    local me = RLX.GetPlayerCoords(ctx.src)
    if not me then return false, T("gone") end
    local n = 0
    for _, netId in ipairs(RLX.GetEntitiesInRadius(me, r) or {}) do
      local okT, kind = pcall(lsmp.getEntityType, netId)
      local busy = false
      if kind == "vehicle" then
        local okS, p = pcall(lsmp.getPedInVehicleSeat, netId, 0)
        busy = okS and p ~= nil
      end
      -- Never players, RLX props or peds, occupied vehicles.
      local isPlayerPed = false
      for _, id in ipairs(lsmp.getPlayers()) do if lsmp.getPlayerPed(id) == netId then isPlayerPed = true end end
      if okT and kind ~= "player" and not isPlayerPed and not busy and not RLX.GetPropFromEntity(netId) and not RLX.GetPedFromEntity(netId) then
        if pcall(lsmp.deleteEntity, netId) then n = n + 1 end
      end
    end
    lsmp.emitClient(ctx.src, "rlx_admin:clearArea", r)
    return true, T("cleared", n, r)
  end,
  spawnped = function(ctx, a)
    local m = word(a.model)
    local me = RLX.GetPlayerCoords(ctx.src)
    if not m or not me then return false, T("bad_args") end
    devPeds = devPeds + 1
    local h = (me.heading or 0) + 180.0
    local rad = math.rad(me.heading or 0)
    local id, err = RLX.AddPed({ id = "admin_ped_" .. devPeds, model = m, coords = { x = me.x - math.sin(rad) * 2.0, y = me.y + math.cos(rad) * 2.0, z = me.z - 1.0 },
      heading = h % 360, behavior = a.behavior == "wander" and "wander" or (a.behavior == "guard" and "guard" or "idle"),
      scenario = word(a.scenario), radius = 15.0, invincible = a.invincible ~= false, calm = true })
    if not id then return false, tostring(err) end
    return true, T("ped_spawned", id)
  end,
  removeped = function(ctx)
    local me = RLX.GetPlayerCoords(ctx.src)
    if not me then return false end
    local best, bd
    for _, p in ipairs(RLX.GetPeds() or {}) do
      local d = math.sqrt((p.coords.x - me.x) ^ 2 + (p.coords.y - me.y) ^ 2 + (p.coords.z - me.z) ^ 2)
      if d <= 15 and (not bd or d < bd) then best, bd = p, d end
    end
    if not best then return false, T("nothing_near") end
    RLX.RemovePed(best.id)
    return true, T("removed", best.id)
  end,
  spawnprop = function(ctx, a)
    local m = word(a.model)
    if not m then return false, T("bad_args") end
    lsmp.emitClient(ctx.src, "rlx_admin:placeProp", m)
    return true, nil
  end,
  removeprop = function(ctx)
    local me = RLX.GetPlayerCoords(ctx.src)
    local ids = me and RLX.GetPropsInRadius(me, 10.0) or {}
    if not ids[1] then return false, T("nothing_near") end
    RLX.RemoveProp(ids[1])
    return true, T("removed", ids[1])
  end,
  -- Living objects: remove the closest one, go to the closest of a kind.
  removeobject = function(ctx)
    local me = RLX.GetPlayerCoords(ctx.src)
    local list = me and RLX.GetObjects({ coords = me, radius = 10.0, limit = 1, dimension = lsmp.getPlayerDimension(ctx.src) }) or {}
    local o = list[1]
    if not o then return false, T("nothing_near") end
    local ok, err = o:remove(ctx.src)
    if not ok then return false, tostring(err or "?") end
    return true, T("object_removed", o.id, o.type)
  end,
  gotoobject = function(ctx, a)
    local kind = text(a.type, 48)
    local me = RLX.GetPlayerCoords(ctx.src)
    local list = (kind and me) and RLX.GetObjects({ type = kind, coords = me, radius = 100000.0, limit = 1 }) or {}
    local o = list[1]
    if not o then return false, T("nothing_near") end
    if (o.dimension or 0) ~= (lsmp.getPlayerDimension(ctx.src) or 0) then RLX.SetPlayerInstance(ctx.src, o.dimension) end
    RLX.SetPlayerCoords(ctx.src, { x = o.coords.x + 1.5, y = o.coords.y, z = o.coords.z + 0.5 }, {})
    return true, nil
  end,
  effect = function(ctx, a)
    local me = RLX.GetPlayerCoords(ctx.src)
    if not me then return false end
    local fx = C.effects and C.effects[int(a.index, 1) or 1]
    if not fx then return false, T("bad_args") end
    RLX.PlayEffect({ coords = { x = me.x, y = me.y + 3.0, z = me.z }, asset = fx.asset, name = fx.name, scale = fx.scale or 1.0, duration = fx.duration })
    return true, nil
  end,
  profilereset = function()
    RLX.ResetProfile()
    return true, T("dev_perf_reset_done")
  end,
  bigmessage = function(ctx, a)
    local title = text(a.title, 60)
    if not title or title == "" then return false, T("bad_args") end
    RLX.ShowBigMessage(-1, { title = title, text = text(a.text, 120) or "", duration = 5000 })
    return true, nil
  end,
}

-- Runs an action for a caller. Returns { ok, msg, extra }.
function Admin.run(ctx, action, args)
  if type(action) ~= "string" or not allowed(ctx, action) then return { ok = false, msg = T("denied") } end
  args = type(args) == "table" and args or {}
  if OWN_RUN[action] then
    local ok, msg, extra = OWN_RUN[action](ctx, args)
    if ok and action ~= "journal" and action ~= "names" and action ~= "blips" and action ~= "devinfo" then
      Admin.journal(ctx, action, describe(action, args))
    end
    return { ok = ok == true, msg = msg, extra = extra }
  end
  local build = LINES[action]
  local line = build and build(args)
  if not line then return { ok = false, msg = T("bad_args") } end
  -- The command runs for the staff member (their permission, their notification).
  local res = lsmp.executeCommand(ctx.src, line)
  if res == "denied" then return { ok = false, msg = T("denied") } end
  if res == "unknown" or res == "invalid" then return { ok = false, msg = T("bad_args") } end
  if res == nil then return { ok = false, msg = T("no_capability") } end
  Admin.journal(ctx, action, describe(action, args))
  if action == "kick" or action == "jail" then
    local id = int(args.id, 0)
    if id and lsmp.playerExists(id) then
      Admin.addHistory(lsmp.getPlayerLsmpId(id), { kind = action, text = text(args.reason, 120) or (args.minutes and (args.minutes .. " min")) or "-", by = ctx.name })
    end
  end
  return { ok = true }
end

-- What the panel needs when it opens.
function Admin.openData(ctx)
  return {
    ok = true, me = ctx.src, name = ctx.name, perms = Admin.perms(ctx),
    players = Admin.playerList(), lists = Admin.lists(), stats = Admin.stats(),
    reports = Admin.reportList(ctx),
    bans = ctx.can("rlx.admin.unban") and bans() or {},
    god = ctx.src and god[ctx.src] == true or false,
  }
end

-- Calls of the panel, by name.
function Admin.rpc(ctx, name, args)
  if not ctx.can("rlx.admin") then return { ok = false, msg = T("denied") } end
  args = type(args) == "table" and args or {}
  if name == "open" then return Admin.openData(ctx) end
  if name == "players" then
    return { ok = true, players = Admin.playerList(), stats = Admin.stats(), reports = Admin.reportList(ctx) }
  end
  if name == "player" then
    local id = int(args.id, 0)
    if not id or not lsmp.playerExists(id) then return { ok = false, msg = T("gone") } end
    return { ok = true, player = Admin.details(id) }
  end
  if name == "bans" then return { ok = true, bans = ctx.can("rlx.admin.unban") and bans() or {} } end
  if name == "dev" then
    if not ctx.can("rlx.admin.dev") then return { ok = false, msg = T("denied") } end
    return { ok = true, dev = Admin.devData() }
  end
  if name == "action" then return Admin.run(ctx, args.action, args.args) end
  return { ok = false, msg = T("bad_args") }
end

lsmp.onCall("rlx_admin:rpc", function(source, name, args)
  if source == nil then return nil end
  return Admin.rpc(Admin.gameCtx(source), name, args)
end)

-- Dev tab: an object placed by the staff member's game (RLX.PlaceObject), kept
-- until removed (a prop of this resource, gone when it restarts).
local devProps = 0
RLX.RegisterNetEvent("rlx_admin:propPlaced", { rate = 2, permission = "rlx.admin.dev" }, function(source, model, spot)
  if type(model) ~= "string" or type(spot) ~= "table" or type(spot.coords) ~= "table" then return end
  devProps = devProps + 1
  local id, err = RLX.AddProp({ id = "admin_prop_" .. devProps, model = model, coords = spot.coords, rotation = spot.rotation, heading = spot.heading, noOffset = spot.noOffset == true })
  RLX.Notify(source, id and T("prop_placed", id) or tostring(err), id and "success" or "error")
  if id then Admin.journal(Admin.gameCtx(source), "spawnprop", model) end
end)
-- Every player's position, for the staff's map blips and names (rlx.admin.names).
lsmp.onCall("rlx_admin:positions", function(source)
  if source == nil or not has(source, "rlx.admin.names") then return {} end
  local out = {}
  for _, id in ipairs(lsmp.getPlayers()) do
    if id ~= source then
      local c = RLX.GetPlayerCoords(id)
      local x = RLX.GetPlayer(id)
      if c then out[#out + 1] = { id = id, name = x and x.name or tostring(lsmp.getPlayerName(id) or "?"), x = c.x, y = c.y, z = c.z, heading = c.heading, dead = x and x.isDead() or nil } end
    end
  end
  return out
end)

lsmp.on("playerLeave", function(src)
  god[src] = nil
end)
