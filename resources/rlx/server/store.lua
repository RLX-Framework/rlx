-- RLX: saving. Everything of value (characters, stashes, company accounts,
-- homes, statements, bags on the ground) goes through here.
--
-- What changes together is saved together: every owner changed since the last
-- save is photographed at the same instant, and written in ONE database
-- transaction. An item given is never saved at its new owner without having
-- left the old one, whatever happens to the server.
--
-- Two steps:
--   1. the journal, a file of rlx's data folder, some 250 ms after a change
--      (Config.Save.journalMs). A line = what changed since the line before.
--   2. the database, every 2 seconds (Config.Save.databaseSeconds). The journal is then
--      emptied.
-- The server is cut in between: the journal is replayed at the next start,
-- before anybody can play. The database is down: the changes wait in the
-- journal, and are written when it comes back.
--
-- Every line has a number, kept in the database by the transaction that wrote
-- it: a line is never written twice, and a journal older or newer than the
-- database (a backup put back) is set aside instead of being replayed.
--
--   Store.define(kind, snapshot[, done])   snapshot(obj, key) -> query name, parameters
--   Store.touch(kind, key, obj)            it changed: saved with the next photograph
--   Store.push(query, params)              a line to add once (a statement...)
--   Store.commit([ops])                    writes now and waits. ops: queries that must
--                                          all succeed, or nothing is written.

Store = {
  kinds = {},       -- [kind] = { snapshot, done }
  dirty = {},       -- [owner] = { kind, key, obj }: changed, not photographed yet
  fresh = {},       -- queries to add once, not photographed yet
  states = {},      -- [owner] = op: photographed, not in the database yet
  deltas = {},      -- the same for the queries to add once, in order
  unwritten = {},   -- journal lines not on the disk yet
  seq = 0,          -- number of the last photograph
  committed = 0,    -- number of the last one in the database
  held = 0,         -- > 0: a change in several steps is going on, no photograph
  stats = { commits = 0, failures = 0, rejected = 0, lines = 0, recovered = 0, lastMs = 0 },
}

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_state (
    k VARCHAR(32) NOT NULL PRIMARY KEY,
    v MEDIUMTEXT NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

DB.SQL.state_get = "SELECT v FROM rlx_state WHERE k = ?"
DB.SQL.state_lock = "SELECT v FROM rlx_state WHERE k = ? FOR UPDATE"
DB.SQL.state_set = "INSERT INTO rlx_state (k, v) VALUES (?, ?) ON DUPLICATE KEY UPDATE v = VALUES(v)"

local JOURNAL_MAX = 4 * 1024 * 1024

local function cfg() return Config.Save or {} end
local function journalOn() return cfg().journal ~= false and Store.path ~= nil end

function Store.define(kind, snapshot, done)
  Store.kinds[kind] = { snapshot = snapshot, done = done }
end

function Store.touch(kind, key, obj)
  Store.dirty[kind .. ":" .. tostring(key)] = { kind = kind, key = key, obj = obj }
end

function Store.push(query, params)
  local op = { q = query, p = params, scope = Store.scope }
  Store.fresh[#Store.fresh + 1] = op
  return op
end

-- Something of this owner is not in the database yet.
function Store.isPending(kind, key)
  local owner = kind .. ":" .. tostring(key)
  return Store.dirty[owner] ~= nil or Store.states[owner] ~= nil
end

function Store.hasPending()
  return next(Store.dirty) ~= nil or next(Store.states) ~= nil or #Store.fresh > 0 or #Store.deltas > 0
end

-- Waits until an owner is entirely in the database. true, or false (too long).
function Store.settle(kind, key, ms)
  local waited = 0
  while Store.isPending(kind, key) do
    if waited >= (ms or 10000) then return false end
    if not Store.busy then Store.commit() end
    if Store.isPending(kind, key) then lsmp.wait(50); waited = waited + 50 end
  end
  return true
end

---------------------------------------------------------------------------
-- The photograph
---------------------------------------------------------------------------

-- Everything that changed, at this instant. Never waits.
function Store.collect()
  if Store.held > 0 or Store.paused then return false end
  if not next(Store.dirty) and #Store.fresh == 0 then return false end
  local dirty, fresh = Store.dirty, Store.fresh
  Store.dirty, Store.fresh = {}, {}
  Store.seq = Store.seq + 1
  local line = { e = Store.epoch, n = Store.seq, b = Store.committed, s = {}, d = {} }
  for owner, it in pairs(dirty) do
    local def = Store.kinds[it.kind]
    local ok, query, params = pcall(def.snapshot, it.obj, it.key)
    if not ok then
      lsmp.error("[RLX] " .. owner .. " cannot be saved: " .. tostring(query))
    elseif query then
      Store.states[owner] = { q = query, p = params, seq = Store.seq, owner = owner, it = it }
      line.s[owner] = { q = query, p = params }
    end
  end
  for _, op in ipairs(fresh) do
    op.seq = Store.seq
    Store.deltas[#Store.deltas + 1] = op
    line.d[#line.d + 1] = { q = op.q, sql = op.sql, p = op.p }
  end
  if journalOn() then Store.unwritten[#Store.unwritten + 1] = line end
  return true
end

---------------------------------------------------------------------------
-- The journal
---------------------------------------------------------------------------

local function diskError(what, err)
  if Store.diskSaid then return end
  Store.diskSaid = true
  lsmp.error(("[RLX] journal: cannot %s (%s). The database is still written, but a crash could lose the last seconds."):format(what, tostring(err)))
end

local function lockDisk()
  while Store.disk do lsmp.wait(0) end
  Store.disk = true
end

local function encodeLine(line)
  if not next(line.s) then line.s = nil end
  line.d = #line.d > 0 and lsmp.json.array(line.d) or nil
  return lsmp.json.encode(line)
end

-- Writes the waiting lines at the end of the file. Waits for the disk.
function Store.writeJournal()
  if #Store.unwritten == 0 or not journalOn() then return true end
  lockDisk()
  if Store.paused then Store.disk = nil; return false end
  local list, out = Store.unwritten, {}
  Store.unwritten = {}
  for _, line in ipairs(list) do
    if line.n > Store.committed then
      local ok, text = pcall(encodeLine, line)
      if ok then out[#out + 1] = text else diskError("write a line", text) end
    end
  end
  if #out > 0 then
    -- The empty line first: a line cut by a crash does not swallow this one.
    local text = "\n" .. table.concat(out, "\n") .. "\n"
    local ok, err = lsmp.fs.writeFile(Store.path, text, { append = true })
    if ok then
      Store.diskSaid = nil
      Store.size = (Store.size or 0) + #text
      Store.stats.lines = Store.stats.lines + #out
    else diskError("write to " .. Store.path, err) end
  end
  Store.disk = nil
  return true
end

-- After a save: the journal is emptied, or shortened to what still waits.
local function compact()
  if not journalOn() or (Store.size or 0) == 0 then return end
  local waiting = next(Store.states) or #Store.deltas > 0
  if waiting and Store.size < JOURNAL_MAX then return end
  lockDisk()
  local text = ""
  if next(Store.states) or #Store.deltas > 0 then
    local line = { e = Store.epoch, n = Store.seq, b = Store.committed, s = {}, d = {} }
    for owner, op in pairs(Store.states) do line.s[owner] = { q = op.q, p = op.p } end
    for i, op in ipairs(Store.deltas) do line.d[i] = { q = op.q, sql = op.sql, p = op.p } end
    text = encodeLine(line) .. "\n"
  end
  local ok, err = lsmp.fs.writeFile(Store.path .. ".tmp", text)
  if ok then ok, err = lsmp.fs.rename(Store.path .. ".tmp", Store.path) end
  if ok then Store.size = #text else diskError("shorten " .. Store.path, err) end
  Store.disk = nil
end

---------------------------------------------------------------------------
-- The database
---------------------------------------------------------------------------

local function marker(text)
  local e, n = tostring(text or ""):match("^(%w+):(%d+)$")
  return e, math.tointeger(tonumber(n or "")) or 0
end

local function sqlOf(op) return op.sql or DB.SQL[op.q] end

-- MySQL refuses this query itself (a value too long...): trying again is useless.
-- Everything else (connection, timeout, deadlock, full disk) is worth another try.
local NO_RIGHT = { [1044] = true, [1045] = true, [1142] = true, [1143] = true }
local function refused(f)
  if f.short then return true end
  local d = f.details or {}
  local class = tostring(d.sqlState or ""):sub(1, 2)
  if NO_RIGHT[tonumber(d.errno) or 0] then return false end
  return class == "21" or class == "22" or class == "23" or class == "42" or tonumber(d.errno) == 1366
end

-- One transaction with everything in `states`, `deltas` and `ops`.
-- true, or false, what failed { op, message, code } (nil op: the database itself).
local function write(states, deltas, ops, seq)
  local failed
  local function run(tx, op)
    local sql = sqlOf(op)
    if not sql then lsmp.warn("[RLX] journal: unknown query " .. tostring(op.q) .. ", ignored"); return end
    local res, code, details = tx:query(sql, op.p or {})
    if res == nil then
      failed = { op = op, code = code, details = details, message = details and details.message or code or "error" }
      error("rlx:stop", 0)
    end
    if op.min and (res.affectedRows or #res) < op.min then
      failed = { op = op, short = true, code = "error", message = op.message or "nothing to change" }
      error("rlx:stop", 0)
    end
    op.result = res
  end
  local already = false
  local ok, err = DB.transaction(function(tx)
    local rows, code, details = tx:query(DB.SQL.state_lock, { "journal" })
    if rows == nil then
      failed = { code = code, details = details, message = details and details.message or code }
      error("rlx:stop", 0)
    end
    -- What the database already holds (an answer lost on the way).
    local e, done = marker(rows[1] and rows[1].v)
    if e ~= Store.epoch then done = 0 end
    if done >= seq then already = true; return true end
    for _, op in pairs(states) do if op.seq > done then run(tx, op) end end
    for _, op in ipairs(deltas) do if op.seq > done then run(tx, op) end end
    for _, op in ipairs(ops) do run(tx, op) end
    run(tx, { q = "state_set", p = { "journal", Store.epoch .. ":" .. seq } })
    return true
  end)
  if ok then return true, nil, already end
  -- Every query passed, the end of the transaction did not: nobody knows yet
  -- whether it is written. Asking again with the same number tells.
  return false, failed or { code = "io", unsure = true, message = tostring(err or "error") }
end

local function reject(op, message)
  Store.stats.rejected = Store.stats.rejected + 1
  lsmp.error(("[RLX] the database refuses a save (%s): %s. Set aside in %s; the others are saved.")
    :format(op.owner or op.q or "query", tostring(message), Store.path and (Store.path .. ".refused") or "nothing"))
  if Store.path then
    local ok, text = pcall(lsmp.json.encode, { at = lsmp.nowMs(), owner = op.owner, q = op.q, sql = op.sql, p = op.p, error = tostring(message) })
    if ok then lsmp.fs.writeFile(Store.path .. ".refused", text .. "\n", { append = true }) end
  end
end

-- Writes everything that waits, and `ops` with it (all or nothing). Waits for
-- the database. true, or false and the reason. A save that fails without ops loses
-- nothing: it stays in the journal and is tried again.
function Store.commit(ops)
  if not DB.pool or not Store.epoch then return false, DB.failed or "database unavailable" end
  while Store.busy do lsmp.wait(0) end
  Store.busy = true
  ops = ops or {}
  local strict = #ops > 0
  local before = Store.seq
  -- With ops, the photograph holds the changes they go with: not in the
  -- journal before the database said yes.
  Store.collect()
  if strict then Store.paused = true end
  if not strict and not next(Store.states) and #Store.deltas == 0 then Store.busy = nil; return true end
  if strict then Store.seq = Store.seq + 1 end
  local seq, t0 = Store.seq, lsmp.nowMs()
  local ok, failed
  local tries, op, mine = 0, nil, false
  for _ = 1, 50 do
    local states, deltas = {}, {}
    for owner, op in pairs(Store.states) do if op.seq <= seq then states[owner] = op end end
    for _, op in ipairs(Store.deltas) do if op.seq <= seq then deltas[#deltas + 1] = op end end
    ok, failed = write(states, deltas, ops, seq)
    if ok then
      for owner, op in pairs(states) do if Store.states[owner] == op then Store.states[owner] = nil end end
      local kept = {}
      for _, op in ipairs(Store.deltas) do if op.seq > seq then kept[#kept + 1] = op end end
      Store.deltas = kept
      Store.committed = seq
      Store.stats.commits = Store.stats.commits + 1
      Store.stats.lastMs = lsmp.nowMs() - t0
      Store.paused, Store.busy = nil, nil
      if Store.down then Store.down = nil; lsmp.log("[RLX] the database answers again: everything is saved") end
      for _, op in pairs(states) do
        local def = op.it and Store.kinds[op.it.kind]
        if def and def.done then pcall(def.done, op.it.obj, op.it.key) end
      end
      compact()
      return true
    end
    op, mine = failed.op, false
    for _, o in ipairs(ops) do if o == op then mine = true end end
    if strict and failed.unsure and tries < 4 then
      tries = tries + 1
      lsmp.wait(300)
      goto again
    end
    if mine or not op or not refused(failed) then break end
    -- One save the database will never take must not block all the others.
    if op.owner and Store.states[op.owner] == op then Store.states[op.owner] = nil end
    for i, d in ipairs(Store.deltas) do if d == op then table.remove(Store.deltas, i); break end end
    reject(op, failed.message)
    ::again::
  end
  Store.stats.failures = Store.stats.failures + 1
  if strict then
    -- Nothing was written: this photograph is taken again, once the caller
    -- has put back what it had changed.
    for owner, op in pairs(Store.states) do
      if op.seq > before then
        Store.states[owner] = nil
        if op.it and not Store.dirty[owner] then Store.dirty[owner] = op.it end
      end
    end
    local kept, again = {}, {}
    for _, op in ipairs(Store.deltas) do
      if op.seq > before then again[#again + 1] = op else kept[#kept + 1] = op end
    end
    for _, op in ipairs(Store.fresh) do again[#again + 1] = op end
    Store.deltas, Store.fresh = kept, again
    local lines = {}
    for _, line in ipairs(Store.unwritten) do if line.n <= before then lines[#lines + 1] = line end end
    Store.unwritten = lines
  elseif not Store.down then
    Store.down = true
    lsmp.error("[RLX] the database does not take the saves (" .. tostring(failed.message) .. "): kept"
      .. (journalOn() and " in the journal" or " in memory") .. " and tried again every few seconds")
  end
  Store.paused, Store.busy = nil, nil
  return false, failed.message, failed.op
end

-- Forgets the queries pushed by a change that was cancelled.
function Store.forget(scope)
  local kept = {}
  for _, op in ipairs(Store.fresh) do if op.scope ~= scope then kept[#kept + 1] = op end end
  Store.fresh = kept
end

---------------------------------------------------------------------------
-- Start and stop
---------------------------------------------------------------------------

local function setAside(why)
  local name = ("%s.%d.old"):format(Store.path, lsmp.nowMs())
  local ok, err = lsmp.fs.rename(Store.path, name)
  lsmp.warn(("[RLX] journal not replayed: %s. Kept in %s%s"):format(why, name, ok and "" or (" (" .. tostring(err) .. ")")))
end

-- Called once the tables exist, before anything is read from the database.
function Store.open()
  local rows = DB.run("state_get", { "journal" })
  if not rows then return false end
  local epoch, done = marker(rows[1] and rows[1].v)
  local known = epoch ~= nil
  if not known then
    epoch = (lsmp.randomBytes(6):gsub(".", function(c) return ("%02x"):format(c:byte()) end))
    done = 0
    if not DB.run("state_set", { "journal", epoch .. ":0" }) then return false end
  end
  Store.epoch, Store.committed, Store.seq = epoch, done, done
  local okDir, dir = pcall(lsmp.getDataPath)
  if okDir and type(dir) == "string" and dir ~= "" then
    pcall(lsmp.fs.mkdir, dir)
    Store.path = dir .. "/journal.log"
  end
  if not Store.path then return true end
  local text = lsmp.fs.readFile(Store.path)
  if type(text) ~= "string" or not text:find("%S") then Store.size = 0; return true end
  Store.size = #text
  local lines, broken = {}, 0
  for raw in text:gmatch("[^\n]+") do
    local ok, line = pcall(lsmp.json.decode, raw)
    if ok and type(line) == "table" and line.e and Util.toInt(line.n) then lines[#lines + 1] = line else broken = broken + 1 end
  end
  local last = done
  for _, line in ipairs(lines) do
    if line.e ~= epoch then setAside("it belongs to another database"); Store.size = 0; return true end
    if (Util.toInt(line.b) or 0) > done then
      setAside("the database is older than it (a backup was put back?)")
      Store.size = 0
      return true
    end
    last = math.max(last, Util.toInt(line.n))
  end
  local n, owners = 0, {}
  for _, line in ipairs(lines) do
    local seq = Util.toInt(line.n)
    if seq > done then
      n = n + 1
      for owner, op in pairs(type(line.s) == "table" and line.s or {}) do
        Store.states[owner] = { q = op.q, p = op.p, seq = seq, owner = owner }
        owners[owner] = true
      end
      for _, op in ipairs(type(line.d) == "table" and line.d or {}) do
        Store.deltas[#Store.deltas + 1] = { q = op.q, sql = op.sql, p = op.p, seq = seq }
      end
    end
  end
  Store.seq = last
  if n == 0 then compact(); return true end
  local ok, err = Store.commit()
  if not ok then
    lsmp.error("[RLX] journal: could not be replayed (" .. tostring(err) .. "). Nothing is lost: it is kept for the next start.")
    return false
  end
  local list = {}
  for owner in pairs(owners) do list[#list + 1] = owner end
  table.sort(list)
  Store.stats.recovered = n
  lsmp.log(("[RLX] the server had stopped abruptly: %d change(s) recovered from the journal (%s)%s")
    :format(n, table.concat(list, ", ", 1, math.min(#list, 8)) .. (#list > 8 and "..." or ""), broken > 0 and ", " .. broken .. " cut line(s) ignored" or ""))
  return true
end

-- To the journal now, without waiting for the next tick (an exchange just ended).
function Store.kick()
  if journalOn() and not Store.kicked then
    Store.kicked = true
    lsmp.createThread(function() Store.kicked = nil; Store.collect(); Store.writeJournal() end)
  end
end

function Store.start()
  setInterval(function()
    if Store.paused or Store.held > 0 then return end
    if not next(Store.dirty) and #Store.fresh == 0 and #Store.unwritten == 0 then return end
    if journalOn() then
      lsmp.createThread(function() Store.collect(); Store.writeJournal() end)
    end
  end, Util.clamp(Util.toInt(cfg().journalMs) or 250, 50, 5000))
  setInterval(function()
    if not Store.busy and Store.hasPending() then lsmp.createThread(function() Store.commit() end) end
  end, math.floor(Util.clamp(Util.toNumber(cfg().databaseSeconds) or 2, 0.5, 60) * 1000))
end

-- Last save, on stop: everything, twice if something changed meanwhile.
function Store.close(ms)
  local limit = lsmp.nowMs() + (ms or 3500)
  repeat
    local ok = Store.commit()
    if not ok then break end
  until not Store.hasPending() or lsmp.nowMs() > limit
  if Store.hasPending() then
    Store.collect()
    Store.writeJournal()
    lsmp.warn("[RLX] stop: the last changes are in the journal, written to the database at the next start")
  end
end

-- The state of the saves, for `rlx doctor`.
function Store.report()
  local waiting = #Store.deltas + #Store.fresh
  for _ in pairs(Store.states) do waiting = waiting + 1 end
  for _ in pairs(Store.dirty) do waiting = waiting + 1 end
  return {
    ok = not Store.down and Store.epoch ~= nil, waiting = waiting, journal = journalOn(), size = Store.size or 0,
    commits = Store.stats.commits, failures = Store.stats.failures, rejected = Store.stats.rejected,
    lastMs = Store.stats.lastMs, recovered = Store.stats.recovered,
  }
end
