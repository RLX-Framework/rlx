-- RLX: settings given by the server owner through LS:MP (lsmp.config): from
-- LSAdmin, from server.cfg (Config.<key>, ReplicatedConfig.<key>) or from
-- "config" of rlx in resources.json. They are laid over the values of
-- shared/config.lua, shared/items.lua, shared/jobs.lua and server/config.lua
-- without editing RLX's files, so they survive every update.
--
--   Locale                     -> Config.Locale
--   Reports.cooldown           -> Config.Reports.cooldown
--   Reports.categories         -> Config.Reports.categories (a JSON object or list)
--   Items.donut                -> a new item, or the fields of an item (JSON)
--   Items.bread.weight         -> one field of an item
--   Jobs.<name>, Gangs.<name>  -> jobs and gangs (JSON, grades as a list)
--   Licenses.<name>            -> a license (its label)
--   Accounts.bank.starting     -> an entry of a list, by its name
--   server.database.password   -> ServerConfig.database.password (server only)
--
-- A value has the type of the setting it replaces (a number stays a number).
-- A JSON object completes a table field by field, a JSON list replaces it, a
-- null removes a field. Items, jobs, gangs, licenses, statuses and accounts
-- changed while running are sent to the players at once. A change saved in
-- LSAdmin applies at once (event configChange); RLX sends the local event
-- rlx:configChanged (key, value, previous). Some settings are read once at
-- start (Config.Modules, the database): those take effect at the next start.

-- >>> config layer: the same code in shared/opconfig.lua and lib/rlx.lua
-- Settings given through LS:MP (lsmp.config) laid over tables of Lua files:
--   a value replaces a setting of the same type ("30" for a number);
--   a JSON object completes a table field by field, a JSON list replaces one;
--   an entry of a list is found by its id or name ("Shops.superette");
--   a new entry can be added to a table of entries of one kind (a new item).
-- The tables are changed in place: code holding them sees the changes. A
-- rebuild puts the files' values back, then lays every setting again.
local ConfigLayer = {}
do
  local function isNull(v) return v == nil or (lsmp.null ~= nil and v == lsmp.null) end

  -- A copy without the JSON nulls.
  local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do if not isNull(x) then t[k] = copy(x) end end
    return t
  end

  -- A list: keys 1..n and nothing else (an empty table is none).
  local function isList(t)
    if type(t) ~= "table" then return false end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n > 0 and n == #t
  end

  -- dst becomes like src, keeping the tables it already has.
  local function fill(dst, src)
    for k in pairs(dst) do if src[k] == nil then dst[k] = nil end end
    for k, v in pairs(src) do
      if type(v) == "table" and type(dst[k]) == "table" then fill(dst[k], v) else dst[k] = copy(v) end
    end
  end

  -- A value turned into the type of `like` ("12" for a number).
  local function convert(value, like)
    local want = type(like)
    if type(value) == want then return value end
    if type(value) == "table" then return nil end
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

  -- JSON text into a table; a table as it is; nil and why otherwise.
  local function asTable(value)
    if type(value) == "table" then return value end
    if type(value) ~= "string" then return nil, "a JSON object or list expected" end
    local s = value:match("^%s*(.-)%s*$")
    local c = s:sub(1, 1)
    if c ~= "{" and c ~= "[" then return nil, "a JSON object or list expected" end
    local ok, t = pcall(lsmp.json.decode, s)
    if ok and type(t) == "table" then return t end
    return nil, "invalid JSON"
  end

  local function join(path, k) return path == "" and tostring(k) or (path .. "." .. tostring(k)) end

  -- A text in several languages ({ en = "Bread", fr = "Pain" }): a plain text can replace it.
  local function isLabel(t)
    if type(t) ~= "table" or type(t.en) ~= "string" then return false end
    for k, v in pairs(t) do
      if type(k) ~= "string" or not k:match("^%l%l$") or type(v) ~= "string" then return false end
    end
    return true
  end

  -- The key of a table for one segment of a path: the key itself, a number,
  -- or the entry of a list whose id (or name) it is.
  local function step(t, seg)
    if type(t) ~= "table" then return nil end
    if t[seg] ~= nil then return seg end
    local n = tonumber(seg)
    if n and t[n] ~= nil then return n end
    if type(seg) == "string" and isList(t) then
      for i, e in ipairs(t) do
        if type(e) == "table" and (e.id == seg or e.name == seg) then return i end
      end
    end
    return nil
  end

  -- `src` laid over a copy of `dst`: fields replace those of dst with their
  -- type, lists are replaced whole, null removes a field.
  local function merge(dst, src, path, hide)
    if isList(src) or (next(src) == nil and isList(dst)) then return copy(src) end
    local out = copy(dst)
    for k, v in pairs(src) do
      local key = step(out, k) or k
      local here, cur = join(path, k), out[key]
      if isNull(v) then
        out[key] = nil
      elseif type(v) == "table" then
        if type(cur) == "table" then
          local m, why = merge(cur, v, here, hide)
          if m == nil then return nil, why end
          out[key] = m
        elseif cur == nil and isList(out) and tonumber(k) == nil then
          -- A new entry of a list, named by its id (or name).
          local e = copy(v)
          if type(out[1]) == "table" and out[1].name ~= nil and out[1].id == nil then e.name = e.name or k else e.id = e.id or k end
          out[#out + 1] = e
        elseif cur == nil then
          out[key] = copy(v)
        else
          return nil, here .. ": expects a " .. type(cur)
        end
      elseif type(cur) == "table" and isLabel(cur) and type(v) == "string" then
        out[key] = v
      elseif type(cur) == "table" then
        return nil, here .. ": expects a JSON object or list"
      elseif cur ~= nil then
        local c = convert(v, cur)
        if c == nil then
          return nil, here .. ": expects a " .. type(cur) .. (hide and "" or (", got " .. tostring(v)))
        end
        out[key] = c
      else
        out[key] = v
      end
    end
    return out
  end

  -- Every entry of `t` has the kind of `v` (tables, or the same scalar type).
  -- A text matches texts in several languages.
  local function oneKind(t, v)
    if type(t) ~= "table" or next(t) == nil then return false end
    for _, e in pairs(t) do
      if type(e) ~= type(v) and not (type(v) == "string" and isLabel(e)) then return false end
    end
    return true
  end

  function ConfigLayer.new()
    local L = { undo = {}, applied = {}, refused = {} }

    local function restore(u)
      if u.appended then
        for i = #u.t, 1, -1 do if rawequal(u.t[i], u.appended) then table.remove(u.t, i) break end end
      elseif u.added then
        u.t[u.k] = nil
      elseif type(u.old) == "table" and type(u.t[u.k]) == "table" then
        fill(u.t[u.k], u.old)
      else
        u.t[u.k] = u.old
      end
    end

    -- One setting. true: done; false, why: refused; nil: not a setting here.
    function L.set(root, path, value, hide)
      local parts = {}
      for p in tostring(path):gmatch("[^%.]+") do parts[#parts + 1] = p end
      if #parts == 0 or isNull(value) then return nil end
      local t = root
      for i = 1, #parts - 1 do
        local k = step(t, parts[i])
        t = k ~= nil and t[k] or nil
        if type(t) ~= "table" then return nil end
      end
      local seg = parts[#parts]
      local k = step(t, seg)
      local cur = k ~= nil and t[k] or nil

      if k == nil then
        -- A new entry (a new item, a new job, a new shop): only in a table of
        -- entries of one kind, never at the top.
        if #parts < 2 then return nil end
        local _, sample = next(t)
        local v = value
        if type(sample) == "table" then
          local why
          v, why = asTable(value)
          if not v then return false, why end
          v = copy(v)
        elseif sample ~= nil then
          v = convert(value, sample)
        end
        if v == nil or not oneKind(t, v) then
          return false, "a new entry must be like the others of " .. table.concat(parts, ".", 1, #parts - 1)
        end
        if isList(t) then
          if type(v) ~= "table" then return false, "a JSON object expected" end
          if t[1].name ~= nil and t[1].id == nil then v.name = v.name or seg else v.id = v.id or seg end
          t[#t + 1] = v
          L.undo[#L.undo + 1] = { t = t, appended = v }
        else
          t[seg] = v
          L.undo[#L.undo + 1] = { t = t, k = seg, added = true }
        end
        return true
      end

      if isLabel(cur) and type(value) == "string" and not value:match("^%s*[{%[]") then
        L.undo[#L.undo + 1] = { t = t, k = k, old = copy(cur) }
        t[k] = value
        return true
      end
      if type(cur) == "table" then
        local v, why = asTable(value)
        if not v then return false, why end
        local m, bad = merge(cur, v, "", hide)
        if m == nil then return false, bad end
        L.undo[#L.undo + 1] = { t = t, k = k, old = copy(cur) }
        fill(cur, m)
        return true
      end

      local c = convert(value, cur)
      if c == nil then
        return false, "expects a " .. type(cur) .. (hide and "" or (", got " .. tostring(value)))
      end
      L.undo[#L.undo + 1] = { t = t, k = k, old = cur }
      t[k] = c
      return true
    end

    -- Puts the files' values back, then lays every entry again:
    -- entries = { { key, root, path, value, hide }, ... }, shorter paths first.
    function L.rebuild(entries)
      for i = #L.undo, 1, -1 do restore(L.undo[i]) end
      L.undo, L.applied, L.refused = {}, {}, {}
      local function depth(e) local _, n = tostring(e.path):gsub("%.", "") return n end
      table.sort(entries, function(a, b)
        local da, db = depth(a), depth(b)
        if da ~= db then return da < db end
        return a.key < b.key
      end)
      for _, e in ipairs(entries) do
        local ok, why = L.set(e.root, e.path, e.value, e.hide)
        if ok then L.applied[e.key] = true elseif ok == false then L.refused[e.key] = why end
      end
    end

    return L
  end

  -- A short view of a setting for the console ({...} for a table).
  function ConfigLayer.show(value)
    if type(value) == "table" then
      local ok, s = pcall(lsmp.json.encode, value)
      s = ok and s or "{...}"
      return #s > 60 and (s:sub(1, 57) .. "...") or s
    end
    local s = tostring(value)
    return #s > 60 and (s:sub(1, 57) .. "...") or s
  end
end
-- <<< config layer

-- values: what LS:MP gives (key -> value); rejected: refused while running
-- (the value before stays, the refusal is still shown by rlx doctor).
OpConfig = { applied = {}, refused = {}, values = {}, rejected = {}, layer = ConfigLayer.new() }

local function api()
  local ok, c = pcall(function() return lsmp.config end)
  if ok and type(c) == "table" and type(c.keys) == "function" and type(c.get) == "function" then return c end
  return nil
end

local function isSecret(key) return key:sub(1, 7) == "server." end

-- Lists of shared/items.lua and shared/jobs.lua, by their own name.
local LISTS = { Items = function() return Items end, Jobs = function() return Jobs end, Gangs = function() return Gangs end }

-- The table a key is laid on and its path in it.
local function target(key)
  if isSecret(key) then
    if not IS_SERVER or type(ServerConfig) ~= "table" then return nil end
    return ServerConfig, key:sub(8)
  end
  -- The whole path ("Items.donut"): a new entry is then one level down, as it must be.
  local head = key:match("^([^%.]+)")
  local list = LISTS[head] and LISTS[head]()
  if type(list) == "table" then return { [head] = list }, key end
  return Config, key
end

-- What the registries hold of the files (items, jobs...): compared before
-- and after, so only what changed is registered again. prefix: the keys
-- that reach each list.
local REGISTRIES = {
  { kind = "job", store = "jobs", add = "addJob", prefix = "Jobs", list = function() return Jobs end },
  { kind = "gang", store = "gangs", add = "addGang", prefix = "Gangs", list = function() return Gangs end },
  { kind = "item", store = "items", add = "addItem", prefix = "Items", list = function() return Items end },
  { kind = "license", store = "licenses", add = "addLicense", prefix = "Licenses", list = function() return Config.Licenses end },
  { kind = "status", store = "statuses", add = "addStatus", prefix = "Status.list", list = function() return Config.Status and Config.Status.list end },
  { kind = "account", store = "accounts", add = "addAccount", prefix = "Accounts", list = function()
    local byName = {}
    for _, a in ipairs(Config.Accounts or {}) do if type(a) == "table" and a.name then byName[a.name] = a end end
    return byName
  end },
}

-- What a registry held before a setting changed an entry (an item, a job
-- another resource registered too): put back when no setting touches it any more.
-- { entry = what it held (nil: nothing) } or { files = true }: the files' own.
OpConfig.saved = {}

-- The names of a list that settings touch now (all = a setting over the whole list).
local function touched(r)
  local names, all = {}, false
  for key in pairs(OpConfig.values) do
    if key == r.prefix or r.prefix:sub(1, #key + 1) == key .. "." then
      all = true
    elseif key:sub(1, #r.prefix + 1) == r.prefix .. "." then
      local name = key:sub(#r.prefix + 2):match("^([^%.]+)")
      if name then names[name] = true end
    end
  end
  return names, all
end

local function snapshot()
  local snap = {}
  for i, r in ipairs(REGISTRIES) do
    local s = {}
    for name, def in pairs(r.list() or {}) do
      local ok, text = pcall(lsmp.json.encode, def)
      s[name] = ok and text or tostring(def)
    end
    snap[i] = s
  end
  return snap
end

-- Registers again what the settings changed, and tells the players.
local function removeAccountOrder(name)
  for j = #Registry.accountOrder, 1, -1 do if Registry.accountOrder[j] == name then table.remove(Registry.accountOrder, j) end end
end

-- Registers an entry of the files (with the settings laid on it).
local function register(r, name, def)
  if r.kind == "license" then return Registry[r.add](name, def) end
  if r.kind == "account" then return Registry[r.add](Util.deepCopy(def)) end
  return Registry[r.add](name, Util.deepCopy(def))
end

-- Takes an entry out of a registry.
local function unregister(r, name)
  Registry[r.store][name] = nil
  if r.kind == "account" then removeAccountOrder(name) end
end

-- End of Registry.load: what the settings touch already is the files' own.
function OpConfig.loaded()
  for _, r in ipairs(REGISTRIES) do
    local names, all = touched(r)
    for name in pairs(r.list() or {}) do
      if all or names[name] then OpConfig.saved[r.kind .. ":" .. name] = { files = true } end
    end
  end
end

-- A resource registered an entry (RLX.RegisterJob...) that a setting touches:
-- the setting stays on top, the resource's entry comes back when it is removed.
function OpConfig.registered(kind, name)
  if not Registry.loaded then return end
  for _, r in ipairs(REGISTRIES) do
    if r.kind == kind then
      local names, all = touched(r)
      local def = (r.list() or {})[name]
      if def ~= nil and (all or names[name]) then
        OpConfig.saved[kind .. ":" .. name] = { entry = Registry[r.store][name] }
        register(r, name, def)
      end
    end
  end
end

local function syncRegistries(before)
  local after = snapshot()
  for i, r in ipairs(REGISTRIES) do
    local old, new, list = before[i], after[i], r.list() or {}
    local names, all = touched(r)
    local store = Registry[r.store]
    local function save(name)
      local key = r.kind .. ":" .. name
      if OpConfig.saved[key] == nil then OpConfig.saved[key] = { entry = store[name] } end
    end
    -- No setting touches it any more: what the registry held comes back.
    for key, s in pairs(OpConfig.saved) do
      local kind, name = key:match("^([^:]+):(.*)$")
      if kind == r.kind and not all and not names[name] then
        OpConfig.saved[key] = nil
        old[name], new[name] = nil, nil -- settled here
        if s.files and list[name] ~= nil then register(r, name, list[name])
        elseif s.files or s.entry == nil then unregister(r, name)
        else
          store[name] = s.entry
          if r.kind == "account" then
            local listed = false
            for _, n in ipairs(Registry.accountOrder) do if n == name then listed = true end end
            if not listed then Registry.accountOrder[#Registry.accountOrder + 1] = name end
          end
        end
        Registry.changed(r.kind, name)
      end
    end
    -- Changed by a setting: registered again.
    -- (or not any more, and nothing was kept: the files' own comes back).
    for name, text in pairs(new) do
      if old[name] ~= text then
        if all or names[name] then save(name) end
        local ok, err = register(r, name, list[name])
        if ok then Registry.changed(r.kind, name) else lsmp.warn("[RLX] setting from LS:MP: " .. tostring(err)) end
      end
    end
    -- Taken away by a setting (null in a JSON list).
    for name in pairs(old) do
      if new[name] == nil then
        if all or names[name] then save(name) end
        unregister(r, name)
        Registry.changed(r.kind, name)
      end
    end
  end
end

-- Lays every setting LS:MP gave again, over the values of the files.
function OpConfig.rebuild()
  local live = IS_SERVER and type(Registry) == "table" and Registry.loaded
  local before = live and snapshot() or nil
  local entries = {}
  for key, value in pairs(OpConfig.values) do
    local root, path = target(key)
    if root then entries[#entries + 1] = { key = key, root = root, path = path, value = value, hide = isSecret(key) } end
  end
  local L = OpConfig.layer
  L.rebuild(entries)
  OpConfig.applied, OpConfig.refused = {}, {}
  for key in pairs(L.applied) do
    OpConfig.applied[key] = isSecret(key) and "(hidden)" or ConfigLayer.show(OpConfig.values[key])
  end
  for key, why in pairs(L.refused) do OpConfig.refused[key] = why end
  for key, why in pairs(OpConfig.rejected) do OpConfig.refused[key] = OpConfig.refused[key] or why end
  if before then syncRegistries(before) end
end

-- One setting (value nil: the files' value comes back). true, or false and why.
function OpConfig.apply(key, value)
  if type(key) ~= "string" or key == "" then return false, "invalid key" end
  if isSecret(key) and not IS_SERVER then return false, "server only" end
  if value ~= nil and lsmp.null ~= nil and value == lsmp.null then value = nil end
  local previous = OpConfig.values[key]
  OpConfig.values[key] = value
  OpConfig.rejected[key] = nil
  OpConfig.rebuild()
  if value == nil or OpConfig.applied[key] then return true end
  local why = OpConfig.refused[key]
  -- Refused: the value it had stays (the files' one, or the last one accepted).
  OpConfig.values[key] = previous
  if why then OpConfig.rejected[key] = why end
  OpConfig.rebuild()
  if why then return false, why end
  return false, "not an RLX setting"
end

-- Every setting LS:MP shows this side. secrets: also the server.* ones.
function OpConfig.applyAll(secrets)
  local c = api()
  if not c then return 0 end
  local okK, keys = pcall(c.keys)
  if not okK or type(keys) ~= "table" then return 0 end
  local mine = {}
  for _, key in ipairs(keys) do
    if type(key) == "string" and (secrets == true) == isSecret(key) then
      local okV, value = pcall(c.get, key)
      if okV and value ~= nil and value ~= lsmp.null then
        OpConfig.values[key] = value
        mine[#mine + 1] = key
      end
    end
  end
  OpConfig.rebuild()
  local n = 0
  for _, key in ipairs(mine) do
    if OpConfig.applied[key] then n = n + 1
    elseif not OpConfig.refused[key] then OpConfig.values[key] = nil end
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
  local shown, sentValue, sentPrevious = ConfigLayer.show(value), value, previous
  if secret then shown, sentValue, sentPrevious = "(hidden)", nil, nil end
  if value == nil then
    lsmp.log("[RLX] setting " .. key .. " removed in LS:MP: back to the value of the files")
  else
    lsmp.log("[RLX] setting " .. key .. " = " .. shown .. " (from LS:MP)")
  end
  lsmp.emit("rlx:configChanged", key, sentValue, sentPrevious)
end)
