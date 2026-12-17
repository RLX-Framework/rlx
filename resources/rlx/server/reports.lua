-- RLX: reports and tickets (reports module), table rlx_reports.
--
-- A player calls the staff (/report <message>), or a resource opens a ticket
-- by itself (an anticheat, a refund request, a bug button...):
--   local id = RLX.CreateReport(source, { message = "...", category = "bug" })
--   RLX.CreateReport(nil, { message = "Speed hack?", category = "anticheat", target = source })
-- The staff claims it, answers, closes it. Tickets are kept in the database:
-- a ticket survives a restart, and a player who comes back sees the answers
-- they missed. Each step runs a hook (createReport, claimReport, replyReport,
-- closeReport) and sends rlx:reportCreated / rlx:reportUpdated, so a resource
-- can show tickets its own way (rlx_admin is one of them), send them to a
-- Discord, sort them...

Reports = { active = {}, categories = {}, cooldowns = {} }

local function enabled() return Modules.on("reports") end
local cfg = function() return Config.Reports or {} end
local function now() return lsmp.nowMs() end

DB.SQL.report_insert = "INSERT INTO rlx_reports (category, status, author, citizenid, name, message, info, created, updated) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)"
DB.SQL.report_update = "UPDATE rlx_reports SET category = ?, status = ?, info = ?, updated = ?, closed = ? WHERE id = ?"
DB.SQL.report_active = "SELECT * FROM rlx_reports WHERE status <> 'closed' ORDER BY id"
DB.SQL.report_get = "SELECT * FROM rlx_reports WHERE id = ?"
DB.SQL.report_closed = "SELECT * FROM rlx_reports WHERE status = 'closed' ORDER BY id DESC LIMIT ?"
DB.SQL.report_by_author = "SELECT * FROM rlx_reports WHERE author = ? ORDER BY id DESC LIMIT ?"
DB.SQL.report_prune = "DELETE FROM rlx_reports WHERE status = 'closed' AND closed < ?"

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_reports (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    category VARCHAR(32) NOT NULL DEFAULT 'general',
    status VARCHAR(16) NOT NULL DEFAULT 'open',
    author VARCHAR(80) NOT NULL DEFAULT '',
    citizenid VARCHAR(16) NOT NULL DEFAULT '',
    name VARCHAR(100) NOT NULL DEFAULT '',
    message TEXT NOT NULL,
    info LONGTEXT NULL,
    created BIGINT NOT NULL,
    updated BIGINT NOT NULL,
    closed BIGINT NULL,
    KEY by_status (status, id),
    KEY by_author (author, id)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

---------------------------------------------------------------------------
-- Categories
---------------------------------------------------------------------------

-- name -> { name, label, permission }. permission: the staff who see and handle
-- them (Config.Reports.permission when not given).
function Reports.registerCategory(name, def)
  if type(name) ~= "string" or not name:match("^[%w_%-]+$") or #name > 32 then return false, "invalid category name" end
  if def == nil then Reports.categories[name] = nil; return true end
  def = type(def) == "table" and def or { label = def }
  local label = def.label
  if label ~= nil and type(label) ~= "string" and not Util.isLocalized(label) then return false, "label: text or { en, fr } expected" end
  if def.permission ~= nil and type(def.permission) ~= "string" then return false, "permission: text expected" end
  Reports.categories[name] = { name = name, label = label or name, permission = def.permission }
  if def.permission then pcall(lsmp.perms.declare, def.permission, Util.tr(label or name)) end
  return true
end

local function categoryOf(name)
  return Reports.categories[name] or Reports.categories.general or { name = "general", label = "general" }
end

-- The name of a category in the server's language.
function Reports.label(category)
  local c = categoryOf(category)
  if c.name == "general" and c.label == "general" then return L("report_cat_general") end
  return Util.tr(c.label)
end

local function permissionOf(category)
  local c = Reports.categories[category]
  return c and c.permission or cfg().permission or "rlx.admin.reports"
end

---------------------------------------------------------------------------
-- People: the author (an LS:MP account), the staff, the player online
---------------------------------------------------------------------------

local function has(src, perm)
  local ok, yes = pcall(lsmp.perms.has, src, perm)
  return ok and yes == true
end

local function accountOf(src)
  local P = Players[src]
  if P then return P.license end
  local id = src and lsmp.getPlayerLsmpId(src)
  return id and ("lsmp:" .. tostring(id)) or nil
end

local function nameOf(src)
  local P = Players[src]
  if P then return P:getName() end
  return tostring(lsmp.getPlayerName(src) or ("#" .. tostring(src)))
end

-- The source of the player behind an account, if online.
local function onlineSource(account)
  if not account or account == "" then return nil end
  for _, src in ipairs(lsmp.getPlayers()) do
    if accountOf(src) == account then return src end
  end
  return nil
end

-- Staff members online who can handle a category.
function Reports.staff(category)
  local perm = permissionOf(category)
  local out = {}
  for _, src in ipairs(lsmp.getPlayers()) do if has(src, perm) then out[#out + 1] = src end end
  return out
end

function Reports.canHandle(src, category)
  if src == nil then return true end -- the console, a resource
  return has(src, permissionOf(category))
end

---------------------------------------------------------------------------
-- Storage
---------------------------------------------------------------------------

local function clean(text, max)
  if type(text) ~= "string" then return nil end
  text = Util.trim(text:gsub("[%c]", " "))
  if text == "" then return nil end
  if #text > max then text = text:sub(1, max) end
  return text
end

local function fromRow(row)
  local info = row.info ~= lsmp.null and lsmp.json.decode(row.info or "") or nil
  info = type(info) == "table" and info or {}
  local closed = row.closed
  if closed == lsmp.null then closed = nil end
  return {
    id = math.tointeger(row.id) or row.id,
    category = row.category,
    status = row.status,
    author = row.author ~= "" and { account = row.author, citizenid = row.citizenid ~= "" and row.citizenid or nil, name = row.name } or nil,
    message = row.message,
    target = info.target,
    coords = info.coords,
    staff = info.staff,
    messages = type(info.messages) == "table" and info.messages or {},
    data = info.data,
    note = info.note,
    unread = info.unread == true or nil,
    created = row.created,
    updated = row.updated,
    closed = closed,
  }
end

local function infoOf(r)
  return lsmp.json.encode(Util.wireSafe({
    target = r.target, coords = r.coords, staff = r.staff, messages = r.messages, data = r.data, note = r.note, unread = r.unread,
  }))
end

local function save(r)
  lsmp.createThread(function()
    local res, err = DB.run("report_update", { r.category, r.status, infoOf(r), r.updated, r.closed or lsmp.null, r.id })
    if not res then lsmp.warn("[RLX] report #" .. tostring(r.id) .. " not saved: " .. tostring(err)) end
  end)
end

-- A copy for the outside, with who is online now.
local function view(r)
  local out = Util.deepCopy(r)
  out.categoryLabel = Reports.label(r.category)
  if out.author then out.author.source = onlineSource(r.author.account) end
  if out.target and out.target.citizenid then out.target.source = PlayerByCitizen[out.target.citizenid] end
  return out
end
Reports.view = view

-- Events are sent once the action is over (never inside the call of another resource).
local function emitLater(name, ...)
  local a = table.pack(...)
  setTimeout(function() lsmp.emit(name, table.unpack(a, 1, a.n)) end, 0)
end

local function changed(r, change)
  r.updated = now()
  save(r)
  emitLater("rlx:reportUpdated", view(r), change)
end

---------------------------------------------------------------------------
-- Messages to people
---------------------------------------------------------------------------

local function tell(src, text, kind, ms)
  if not src then return end
  lsmp.emitClient(src, "rlx:notify", text, kind or "info", ms or 8000)
  lsmp.emitClient(src, "rlx:chatSystem", text)
end

local function tellStaff(r, text, exceptSrc)
  for _, src in ipairs(Reports.staff(r.category)) do
    if src ~= exceptSrc then lsmp.emitClient(src, "rlx:notify", text, "warning", 10000) end
  end
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

-- Opens a ticket. src: the player who writes it, or nil (a resource, the console).
-- opts: { message, category, target (a source or a citizenid), data, name }.
-- Returns its id, or nil and the reason. Waits for the database.
function Reports.create(src, opts)
  if not enabled() then return nil, "module_disabled:reports" end
  opts = type(opts) == "table" and opts or { message = opts }
  local c = cfg()
  src = Util.toInt(src)
  if src and not lsmp.playerExists(src) then return nil, E("report_bad_player") end
  local message = clean(opts.message, Util.toInt(c.maxLength) or 500)
  if not message then return nil, E("report_empty") end
  local category = type(opts.category) == "string" and opts.category or "general"
  if not Reports.categories[category] then return nil, E("report_category") end
  if opts.data ~= nil and type(opts.data) ~= "table" then return nil, "data: table expected" end

  local account = src and accountOf(src) or ""
  if src then
    -- Players: a pause between two tickets, and a few open at most.
    local wait = (Util.toInt(c.cooldown) or 60) * 1000
    local last = Reports.cooldowns[account]
    if wait > 0 and last and now() - last < wait then
      return nil, E("report_wait", math.ceil((wait - (now() - last)) / 1000))
    end
    local open, max = 0, Util.toInt(c.maxOpen) or 3
    for _, r in pairs(Reports.active) do if r.author and r.author.account == account then open = open + 1 end end
    if max > 0 and open >= max then return nil, E("report_too_many", max) end
  end

  local target
  if opts.target ~= nil then
    local tsrc = Util.toInt(opts.target)
    local P = tsrc and Players[tsrc] or (type(opts.target) == "string" and PlayerByCitizen[opts.target] and Players[PlayerByCitizen[opts.target]])
    if P then target = { citizenid = P.citizenid, name = P:getName() }
    elseif tsrc and lsmp.playerExists(tsrc) then target = { name = nameOf(tsrc) }
    elseif type(opts.target) == "string" then target = { citizenid = opts.target:sub(1, 16) }
    else return nil, E("report_bad_player") end
  end

  local data, why = Hooks.run("createReport", {
    source = src, category = category, message = message, target = target, data = opts.data,
  })
  if not data then return nil, why or E("refused") end
  category = Reports.categories[data.category] and data.category or category
  message = clean(data.message, Util.toInt(c.maxLength) or 500) or message

  local P = src and Players[src]
  local coords = src and API.fns.getPlayerCoords(nil, src) or nil
  local t = now()
  local r = {
    category = category, status = "open", message = message,
    author = src and { account = account, citizenid = P and P.citizenid or nil, name = nameOf(src) } or nil,
    target = data.target, coords = coords, messages = {}, data = type(data.data) == "table" and data.data or nil,
    created = t, updated = t,
  }
  if not src and type(opts.name) == "string" then r.author = { account = "", name = opts.name:sub(1, 100) } end
  local res, err = DB.run("report_insert", { category, "open", account, P and P.citizenid or "", r.author and r.author.name or "",
    message, infoOf(r), t, t })
  if not res then return nil, tostring(err or "database unavailable") end
  r.id = math.tointeger(res.insertId) or res.insertId
  Reports.active[r.id] = r
  if src then Reports.cooldowns[account] = t end

  local staff = Reports.staff(category)
  tellStaff(r, L("report_new", r.id, r.author and r.author.name or "RLX", message:sub(1, 120)))
  if src then
    tell(src, #staff > 0 and L("report_sent", r.id) or L("report_nobody", r.id), #staff > 0 and "success" or "warning")
  end
  if Logs and Logs.write then
    Logs.write("reports", L("log_report_new", r.id, Reports.label(category)), (src and Logs.who(src) or (r.author and r.author.name) or "RLX") .. "\n" .. message, "warning")
  end
  emitLater("rlx:reportCreated", view(r))
  return r.id
end

local function activeOr(id)
  id = Util.toInt(id)
  local r = id and Reports.active[id]
  if not r then return nil, E("report_gone") end
  return r
end

-- A staff member (src; nil: the console or a resource) takes the ticket.
function Reports.claim(id, src)
  local r, err = activeOr(id)
  if not r then return false, err end
  src = Util.toInt(src)
  if not Reports.canHandle(src, r.category) then return false, E("report_denied") end
  local data, why = Hooks.run("claimReport", { source = src, id = r.id, category = r.category })
  if not data then return false, why or E("refused") end
  r.status = "claimed"
  r.staff = src and { account = accountOf(src), name = nameOf(src) } or { name = "RLX" }
  local author = r.author and onlineSource(r.author.account)
  if author and author ~= src then tell(author, L("report_taken", r.id), "success") end
  changed(r, "claimed")
  return true
end

-- A message in the ticket: from its author (src is them), from the staff, or
-- from a resource (src nil). The other side is told.
function Reports.reply(id, src, text)
  local r, err = activeOr(id)
  if not r then return false, err end
  src = Util.toInt(src)
  text = clean(text, Util.toInt(cfg().maxLength) or 500)
  if not text then return false, E("report_empty") end
  local fromAuthor = src ~= nil and r.author ~= nil and accountOf(src) == r.author.account
  if src and not fromAuthor and not Reports.canHandle(src, r.category) then return false, E("report_denied") end
  local data, why = Hooks.run("replyReport", { source = src, id = r.id, text = text, fromStaff = not fromAuthor })
  if not data then return false, why or E("refused") end
  text = clean(data.text, Util.toInt(cfg().maxLength) or 500) or text
  local msg = { from = fromAuthor and "player" or "staff", name = src and nameOf(src) or "RLX", text = text, at = now() }
  r.messages[#r.messages + 1] = msg
  while #r.messages > 50 do table.remove(r.messages, 1) end
  if fromAuthor then
    local staffSrc = r.staff and onlineSource(r.staff.account)
    local line = L("report_player_reply", r.id, msg.name, text:sub(1, 120))
    if staffSrc then lsmp.emitClient(staffSrc, "rlx:notify", line, "warning", 10000) else tellStaff(r, line, src) end
  else
    -- A staff member answers and takes the ticket if nobody had it.
    if r.status == "open" and src then
      r.status, r.staff = "claimed", { account = accountOf(src), name = nameOf(src) }
    end
    local author = r.author and onlineSource(r.author.account)
    if author then tell(author, L("report_staff_reply", r.id, text), "info", 12000)
    elseif r.author and r.author.account ~= "" then r.unread = true end
  end
  changed(r, "reply")
  return true
end

-- Closes the ticket, with an optional note for its author.
function Reports.close(id, src, note)
  local r, err = activeOr(id)
  if not r then return false, err end
  src = Util.toInt(src)
  local fromAuthor = src ~= nil and r.author ~= nil and accountOf(src) == r.author.account
  if src and not fromAuthor and not Reports.canHandle(src, r.category) then return false, E("report_denied") end
  note = clean(note, 300)
  local data, why = Hooks.run("closeReport", { source = src, id = r.id, note = note, byAuthor = fromAuthor })
  if not data then return false, why or E("refused") end
  note = clean(data.note, 300)
  r.status, r.note, r.closed = "closed", note, now()
  if not r.staff and src and not fromAuthor then r.staff = { account = accountOf(src), name = nameOf(src) } end
  Reports.active[r.id] = nil
  local author = r.author and onlineSource(r.author.account)
  if author and not fromAuthor then
    tell(author, note and L("report_closed_note", r.id, note) or L("report_closed", r.id), "info", 12000)
  elseif not author and note and r.author and r.author.account ~= "" then
    r.unread = true
  end
  changed(r, "closed")
  return true
end

-- One ticket (a closed one is read from the database: waits).
function Reports.get(id)
  id = Util.toInt(id)
  if not id then return nil, E("report_gone") end
  if Reports.active[id] then return view(Reports.active[id]) end
  local rows = DB.run("report_get", { id })
  if not rows or not rows[1] then return nil, E("report_gone") end
  return view(fromRow(rows[1]))
end

-- Tickets. filter: { status = "active" (open and claimed, default) | "open" |
-- "claimed" | "closed", category, source (tickets this staff member can handle),
-- limit }. Closed ones come from the database (waits).
function Reports.list(filter)
  filter = type(filter) == "table" and filter or {}
  local status = filter.status or "active"
  local limit = math.max(1, math.min(Util.toInt(filter.limit) or 100, 500))
  local list = {}
  if status == "closed" then
    for _, row in ipairs(DB.run("report_closed", { limit }) or {}) do list[#list + 1] = fromRow(row) end
  else
    for _, r in pairs(Reports.active) do
      if status == "active" or r.status == status then list[#list + 1] = r end
    end
    table.sort(list, function(a, b) return a.id > b.id end)
  end
  local out = {}
  local staffSrc = Util.toInt(filter.source)
  for _, r in ipairs(list) do
    if (not filter.category or r.category == filter.category) and (not staffSrc or Reports.canHandle(staffSrc, r.category)) then
      out[#out + 1] = view(r)
      if #out >= limit then break end
    end
  end
  return out
end

-- The tickets of one player (theirs, open and closed, newest first). Waits.
function Reports.forPlayer(src, limit)
  local account = accountOf(Util.toInt(src))
  if not account then return nil, E("report_bad_player") end
  local out = {}
  for _, row in ipairs(DB.run("report_by_author", { account, math.max(1, math.min(Util.toInt(limit) or 10, 50)) }) or {}) do
    local r = Reports.active[math.tointeger(row.id) or row.id] or fromRow(row)
    out[#out + 1] = view(r)
  end
  return out
end

---------------------------------------------------------------------------
-- Start, players who come back
---------------------------------------------------------------------------

function Reports.init()
  if not enabled() then return end
  for _, row in ipairs(DB.run("report_active", {}) or {}) do
    local r = fromRow(row)
    Reports.active[r.id] = r
  end
  local days = Util.toInt(cfg().keepDays) or 30
  if days > 0 then DB.run("report_prune", { now() - days * 86400000 }) end
end

-- Answers a player missed while away (the last 5 tickets they wrote).
lsmp.on("rlx:playerLoaded", function(src)
  if not enabled() then return end
  local account = accountOf(src)
  lsmp.createThread(function()
    lsmp.wait(4000)
    for _, row in ipairs(DB.run("report_by_author", { account, 5 }) or {}) do
      local id = math.tointeger(row.id) or row.id
      local r = Reports.active[id] or fromRow(row)
      if r.unread and lsmp.playerExists(src) then
        local last = r.messages[#r.messages]
        if r.status == "closed" then
          tell(src, r.note and L("report_closed_note", r.id, r.note) or L("report_closed", r.id), "info", 12000)
        elseif last and last.from == "staff" then
          tell(src, L("report_staff_reply", r.id, last.text), "info", 12000)
        end
        r.unread = nil
        save(r)
      end
    end
  end)
end)

---------------------------------------------------------------------------
-- Commands: /report <message>, /reportreply <message>
---------------------------------------------------------------------------

function Reports.registerCommands()
  if not enabled() or cfg().command == false then return end
  Commands.register("report", {
    permission = false, console = false,
    params = { { name = "message", type = "text", optional = true } },
  }, function(ctx, a)
    if not a.message or a.message == "" then
      local mine = {}
      for _, r in pairs(Reports.active) do
        if r.author and r.author.account == accountOf(ctx.source) then mine[#mine + 1] = r end
      end
      table.sort(mine, function(x, y) return x.id < y.id end)
      if #mine == 0 then return ctx.reply(L("report_usage"), "info") end
      for _, r in ipairs(mine) do
        ctx.reply(L("report_line", r.id, L(r.status == "claimed" and "report_status_claimed" or "report_status_open"), r.message:sub(1, 80)))
      end
      return
    end
    local id, err = Reports.create(ctx.source, { message = a.message })
    if not id then ctx.reply(tostring(err), "error") end
  end)
  Commands.register("reportreply", {
    permission = false, console = false,
    params = { { name = "message", type = "text" } },
  }, function(ctx, a)
    -- The newest open ticket of this player.
    local best
    for _, r in pairs(Reports.active) do
      if r.author and r.author.account == accountOf(ctx.source) and (not best or r.id > best.id) then best = r end
    end
    if not best then return ctx.reply(L("report_none"), "error") end
    local ok, err = Reports.reply(best.id, ctx.source, a.message)
    ctx.reply(ok and L("report_replied", best.id) or tostring(err), ok and "success" or "error")
  end)
end

-- The categories of the config (Config.Reports.categories).
for name, def in pairs(cfg().categories or {}) do Reports.registerCategory(name, def) end
if not Reports.categories.general then Reports.registerCategory("general", { label = "general" }) end
