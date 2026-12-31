-- RLX: database (MySQL / MariaDB).
--
-- Every framework query is named in DB.SQL: the test harness
-- simulates them, tools/rlx_sql_check.lua tries them on a real database.
-- Functions that wait for the database are called from a handler
-- (lsmp.on, lsmp.onCall, lsmp.onClient) or an lsmp.createThread.

-- The secret settings given through LS:MP (server.database.password...: shared/opconfig.lua),
-- before the first connection.
OpConfig.applyAll(true)

DB = { ready = false, failed = nil, pool = nil }

DB.SCHEMA = {
  -- An LS:MP account.
  [[CREATE TABLE IF NOT EXISTS rlx_users (
    lsmp_id BIGINT NOT NULL PRIMARY KEY,
    name VARCHAR(64) NOT NULL,
    created BIGINT NOT NULL,
    last_seen BIGINT NOT NULL,
    max_chars INT NULL,
    data TEXT NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
  -- A character. citizenid: short unique id, to use as the
  -- owner in the tables of other resources.
  [[CREATE TABLE IF NOT EXISTS rlx_characters (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    citizenid VARCHAR(16) NOT NULL,
    lsmp_id BIGINT NOT NULL,
    slot INT NOT NULL DEFAULT 1,
    firstname VARCHAR(32) NOT NULL,
    lastname VARCHAR(32) NOT NULL,
    dob VARCHAR(10) NOT NULL,
    sex CHAR(1) NOT NULL,
    height INT NOT NULL DEFAULT 175,
    accounts TEXT NOT NULL,
    job VARCHAR(64) NOT NULL,
    job_grade INT NOT NULL DEFAULT 0,
    gang VARCHAR(64) NOT NULL,
    gang_grade INT NOT NULL DEFAULT 0,
    duty TINYINT NOT NULL DEFAULT 0,
    inventory MEDIUMTEXT NOT NULL,
    metadata MEDIUMTEXT NOT NULL,
    skin MEDIUMTEXT NOT NULL,
    position VARCHAR(255) NOT NULL DEFAULT '',
    created BIGINT NOT NULL,
    last_played BIGINT NOT NULL,
    deleted TINYINT NOT NULL DEFAULT 0,
    UNIQUE KEY by_citizenid (citizenid),
    KEY by_owner (lsmp_id, deleted)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
}

-- Columns added later (an existing column gives error 1060,
-- harmless).
DB.MIGRATIONS = {}

local CHAR_COLUMNS = "id, citizenid, lsmp_id, slot, firstname, lastname, dob, sex, height, accounts, job, job_grade, gang, gang_grade, duty, inventory, metadata, skin, position, created, last_played"

DB.SQL = {
  ping = "SELECT 1 AS ok",
  user_get = "SELECT lsmp_id, name, max_chars, data FROM rlx_users WHERE lsmp_id = ?",
  user_upsert = "INSERT INTO rlx_users (lsmp_id, name, created, last_seen, data) VALUES (?, ?, ?, ?, '{}') ON DUPLICATE KEY UPDATE name = VALUES(name), last_seen = VALUES(last_seen)",
  user_set_max = "UPDATE rlx_users SET max_chars = ? WHERE lsmp_id = ?",
  chars_list = "SELECT id, citizenid, slot, firstname, lastname, dob, sex, height, job, job_grade, accounts, inventory, last_played FROM rlx_characters WHERE lsmp_id = ? AND deleted = 0 ORDER BY slot, id",
  char_get = "SELECT " .. CHAR_COLUMNS .. " FROM rlx_characters WHERE id = ? AND lsmp_id = ? AND deleted = 0",
  char_by_citizenid = "SELECT id, lsmp_id, firstname, lastname FROM rlx_characters WHERE citizenid = ? AND deleted = 0",
  citizenid_taken = "SELECT id FROM rlx_characters WHERE citizenid = ?",
  char_insert = "INSERT INTO rlx_characters (citizenid, lsmp_id, slot, firstname, lastname, dob, sex, height, accounts, job, job_grade, gang, gang_grade, duty, inventory, metadata, skin, position, created, last_played) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
  char_save = "UPDATE rlx_characters SET firstname = ?, lastname = ?, accounts = ?, job = ?, job_grade = ?, gang = ?, gang_grade = ?, duty = ?, inventory = ?, metadata = ?, skin = ?, position = ?, last_played = ? WHERE id = ?",
  char_delete = "UPDATE rlx_characters SET deleted = 1 WHERE id = ? AND lsmp_id = ?",
}

-- A named query of DB.SQL. Returns the result, or nil and a message.
function DB.run(key, params)
  local sql = DB.SQL[key]
  if not sql then error("RLX: unknown query " .. tostring(key)) end
  return DB.query(sql, params)
end

-- Any query (with ?). Waits for the database. who: the resource that asks
-- (rlx when nil), for rlx profile.
function DB.query(sql, params, who)
  if not DB.pool then return nil, DB.failed or "database unavailable" end
  local t0 = lsmp.nowMs()
  local res, err, details = DB.pool:query(sql, params or {})
  if Profile then Profile.query(who or "rlx", sql, lsmp.nowMs() - t0, res == nil) end
  if res == nil then
    local msg = (details and details.message) or err or "error"
    return nil, msg
  end
  return res
end

-- fn(tx) with tx:query: everything is written, or nothing (fn raises an error).
-- Returns true, or false and the reason. Waits for the database.
function DB.transaction(fn)
  if not DB.pool then return false, DB.failed or "database unavailable" end
  local t0 = lsmp.nowMs()
  local ok, res, err = pcall(function() return DB.pool:transaction(fn) end)
  local good = ok and res ~= nil and res ~= false
  if Profile then Profile.query("rlx", "(save)", lsmp.nowMs() - t0, not good) end
  if good then return true end
  return false, tostring((not ok and res) or err or "error")
end

-- Waits until the database is ready (at most `ms`). Returns true if it is.
function DB.waitReady(ms)
  local waited = 0
  while not DB.ready and not DB.failed and waited < (ms or 15000) do
    lsmp.wait(100)
    waited = waited + 100
  end
  return DB.ready
end

function DB.init()
  local cfg = ServerConfig.database
  local opts = {
    host = cfg.host, port = cfg.port, user = cfg.user, password = cfg.password,
    database = cfg.database, connectionLimit = cfg.connectionLimit or 8,
    -- A stuck database server (it accepts the connection, then never answers)
    -- makes a query fail instead of waiting forever.
    connectTimeoutMs = cfg.connectTimeoutMs or 10000,
    queryTimeoutMs = cfg.queryTimeoutMs or 60000,
  }
  local okPool, pool, err = pcall(lsmp.mysql.createPool, opts)
  if not okPool then
    -- An LS:MP without these two options: the pool without them.
    opts.connectTimeoutMs, opts.queryTimeoutMs = nil, nil
    pool, err = lsmp.mysql.createPool(opts)
  end
  if not pool then
    DB.failed = "createPool : " .. tostring(err or lsmp.getLastError())
    if err == "permission" or lsmp.getLastError() == "permission" then
      DB.failed = DB.failed .. ' (set "rlx": { "sandbox": false } in resources.json)'
    end
    lsmp.error("[RLX] database unavailable: " .. DB.failed)
    return false
  end
  DB.pool = pool
  -- Still nothing after 15 seconds: say so, instead of a silent wait.
  lsmp.createThread(function()
    lsmp.wait(15000)
    if not DB.ready and not DB.failed then
      lsmp.warn(("[RLX] the database at %s:%s has not answered for 15 seconds: is MySQL/MariaDB running, or stuck? (restart it)")
        :format(tostring(cfg.host), tostring(cfg.port or 3306)))
    end
  end)
  for _, sql in ipairs(DB.SCHEMA) do
    local res, e = DB.query(sql)
    if res == nil then
      DB.failed = e
      DB.pool = nil
      lsmp.error("[RLX] could not create the tables: " .. tostring(e))
      return false
    end
  end
  for _, sql in ipairs(DB.MIGRATIONS) do
    local res, e = DB.query(sql)
    if res == nil and not tostring(e):find("Duplicate column") then
      lsmp.warn("[RLX] migration: " .. tostring(e))
    end
  end
  -- What a crash left in the journal goes to the database before anybody reads it.
  if not Store.open() then
    DB.failed = "the journal could not be replayed"
    lsmp.error("[RLX] " .. DB.failed .. ": nobody can play until the database answers. Restart the server.")
    return false
  end
  Store.start()
  DB.ready = true
  lsmp.log("[RLX] database ready")
  return true
end

-- JSON of the text columns (accounts, inventory, metadata, skin, position).
function DB.decode(text, fallback)
  if type(text) ~= "string" or text == "" then return fallback end
  local v = lsmp.json.decode(text)
  if v == nil then return fallback end
  return v
end

function DB.encode(v)
  if v == nil then return "" end
  return lsmp.json.encode(v)
end
