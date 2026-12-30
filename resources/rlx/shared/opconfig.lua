-- RLX: settings given by the server owner through LS:MP (lsmp.config): from
-- LSAdmin, from server.cfg (Config.<key>, ReplicatedConfig.<key>) or from
-- "config" of rlx in resources.json. They replace the values of
-- shared/config.lua and server/config.lua without editing RLX's files, so they
-- survive every update.
--
--   Locale                     -> Config.Locale
--   Seasons.layer              -> Config.Seasons.layer
--   Reports.cooldown           -> Config.Reports.cooldown
--   server.database.password   -> ServerConfig.database.password (server only)
--
-- Only settings that exist are changed, with the same type (a number stays a
-- number). A change saved in LSAdmin applies at once (event configChange);
-- RLX sends the local event rlx:configChanged (key, value, previous). Some
-- settings are read once at start (Config.Modules, the database): those take
-- effect at the next start.

OpConfig = { applied = {}, refused = {}, original = {} }

local function api()
  local ok, c = pcall(function() return lsmp.config end)
  if ok and type(c) == "table" and type(c.keys) == "function" and type(c.get) == "function" then return c end
  return nil
end

local function isSecret(key) return key:sub(1, 7) == "server." end

-- The table holding a setting and the name of the setting in it.
local function resolve(key)
  local root, path = Config, key
  if isSecret(key) then
    if not IS_SERVER or type(ServerConfig) ~= "table" then return nil end
    root, path = ServerConfig, key:sub(8)
  end
  local parts = {}
  for p in path:gmatch("[^%.]+") do parts[#parts + 1] = Util.toInt(p) or p end
  if #parts == 0 then return nil end
  local t = root
  for i = 1, #parts - 1 do
    t = type(t) == "table" and t[parts[i]] or nil
  end
  if type(t) ~= "table" then return nil end
  return t, parts[#parts]
end

-- A value of LS:MP turned into the type the setting has ("12" for a number).
local function convert(value, like)
  local want = type(like)
  if value == nil or type(value) == want then return value end
  if want == "number" then return tonumber(value) end
  if want == "boolean" then
    local s = tostring(value):lower()
    if s == "true" or s == "1" or s == "yes" or s == "on" then return true end
    if s == "false" or s == "0" or s == "no" or s == "off" then return false end
    return nil
  end
  if want == "string" then return tostring(value) end
  return nil
end

-- One setting: value nil puts back the value of the files.
function OpConfig.apply(key, value)
  if type(key) ~= "string" or key == "" then return false, "invalid key" end
  local t, leaf = resolve(key)
  if not t then
    if isSecret(key) and not IS_SERVER then return false, "server only" end
    return false, "not an RLX setting"
  end
  if OpConfig.original[key] == nil and t[leaf] ~= nil then OpConfig.original[key] = { value = t[leaf] } end
  local base = OpConfig.original[key] and OpConfig.original[key].value
  if base == nil then return false, "not an RLX setting" end
  if type(base) == "table" then return false, "a list or a table: set its fields one by one" end
  if value == nil then
    t[leaf] = base
    OpConfig.applied[key], OpConfig.refused[key] = nil, nil
    return true
  end
  local v = convert(value, base)
  if v == nil then
    -- The value of a secret is never repeated, even when it is wrong.
    OpConfig.refused[key] = isSecret(key) and ("expects a %s"):format(type(base))
      or ("expects a %s, got %s"):format(type(base), tostring(value))
    return false, OpConfig.refused[key]
  end
  t[leaf] = v
  OpConfig.applied[key] = isSecret(key) and "(hidden)" or v
  OpConfig.refused[key] = nil
  return true
end

-- Every setting LS:MP shows this side. secrets: also the server.* ones.
function OpConfig.applyAll(secrets)
  local c = api()
  if not c then return 0 end
  local okK, keys = pcall(c.keys)
  if not okK or type(keys) ~= "table" then return 0 end
  local n = 0
  for _, key in ipairs(keys) do
    if type(key) == "string" and (secrets == true) == isSecret(key) then
      local okV, value = pcall(c.get, key)
      if okV and value ~= nil and value ~= lsmp.null and OpConfig.apply(key, value) then n = n + 1 end
    end
  end
  return n
end

-- What rlx doctor shows: { applied = { "Locale = fr" }, refused = { "Seasons = ..." } }.
function OpConfig.report()
  local a, r = {}, {}
  for k, v in pairs(OpConfig.applied) do a[#a + 1] = k .. " = " .. tostring(v) end
  for k, why in pairs(OpConfig.refused) do r[#r + 1] = k .. " (" .. why .. ")" end
  table.sort(a)
  table.sort(r)
  return { applied = a, refused = r }
end

-- The owner's own settings, at once (shared/config.lua is loaded just before).
OpConfig.applyAll(false)

-- Changed in LSAdmin or with "config set": applied live.
lsmp.on("configChange", function(key, value, previous)
  if value == lsmp.null then value = nil end
  if previous == lsmp.null then previous = nil end
  if type(key) ~= "string" then return end
  local ok = OpConfig.apply(key, value)
  if not ok then
    -- An RLX setting with a wrong value: said at once (another resource's key stays silent).
    if OpConfig.refused[key] then
      lsmp.log("[RLX] setting " .. key .. " refused: " .. OpConfig.refused[key] .. " (the current value stays)")
    end
    return
  end
  -- A secret (server.*) is never shown nor sent to the other resources.
  local secret = isSecret(key)
  local shown, sentValue, sentPrevious = tostring(value), value, previous
  if secret then shown, sentValue, sentPrevious = "(hidden)", nil, nil end
  if value == nil then
    lsmp.log("[RLX] setting " .. key .. " removed in LS:MP: back to the value of the files")
  else
    lsmp.log("[RLX] setting " .. key .. " = " .. shown .. " (from LS:MP)")
  end
  lsmp.emit("rlx:configChanged", key, sentValue, sentPrevious)
end)
