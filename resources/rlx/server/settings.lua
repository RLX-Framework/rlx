-- RLX: player settings, kept with their account (data column of
-- rlx_users): keys, HUD preferences, and whatever resources want.
-- The client reads and writes them (RLX.GetSetting / RLX.SetSetting).

Settings = { cache = {} } -- [source] = table

DB.SQL.user_data_set = "UPDATE rlx_users SET data = ? WHERE lsmp_id = ?"

local MAX_BYTES = 16384

local function lsmpIdOf(src)
  local s = Sessions[src]
  return s and s.lsmpId or lsmp.getPlayerLsmpId(src)
end

function Settings.load(src)
  if Settings.cache[src] then return Settings.cache[src] end
  local data = {}
  local id = lsmpIdOf(src)
  if id and DB.ready then
    local rows = DB.run("user_get", { id })
    local all = rows and rows[1] and DB.decode(rows[1].data, {}) or {}
    data = type(all.settings) == "table" and all.settings or {}
  end
  Settings.cache[src] = data
  return data
end

function Settings.set(src, key, value)
  if type(key) ~= "string" or #key > 64 or not key:match("^[%w_%.%-]+$") then return false, "invalid setting" end
  local data = Settings.load(src)
  local old = data[key]
  data[key] = value
  local ok, text = pcall(lsmp.json.encode, data)
  if not ok or #text > MAX_BYTES then data[key] = old; return false, "setting too large" end
  local id = lsmpIdOf(src)
  if id and DB.ready and not lsmp.isPlayerGuest(src) then
    local rows = DB.run("user_get", { id })
    local all = rows and rows[1] and DB.decode(rows[1].data, {}) or {}
    all.settings = data
    DB.run("user_data_set", { DB.encode(all), id })
  end
  lsmp.emit("rlx:settingChanged", src, key, value)
  return true
end

lsmp.on("playerLeave", function(src) Settings.cache[src] = nil end)
