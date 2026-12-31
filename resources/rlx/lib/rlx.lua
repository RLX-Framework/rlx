-- RLX: library for YOUR resources.
--
-- 1. In your manifest.json (LS:MP 0.7.1 or later), load the one rlx exports:
--      "dependencies": "rlx",
--      "shared_scripts": ["@rlx/lib/rlx.lua"]     (or server_scripts / client_scripts)
-- 2. Use the RLX table:
--      local xPlayer = RLX.GetPlayer(source)
--      xPlayer.addMoney(100, "salary")      -- or xPlayer:addMoney(100)
--      if xPlayer.job.name == "police" then ... end
--
-- This file holds no game logic: it talks to the rlx resource.
-- It works on the server and on the client. Nothing to copy, nothing to
-- update: your resource always runs the version of the installed rlx.
--
-- Good to know:
--   * Calls between Lua resources are immediate. Those that wait for the
--     database (RLX.DB.*, SavePlayer) must be made from a handler
--     (lsmp.on, lsmp.onClient, lsmp.onCall, an RLX command) or lsmp.createThread.
--   * An error does not break your script: the function returns nil and the
--     message (and writes it in the console).

RLX = RLX or {}
-- The version of RLX this copy comes from (numbers 1 to 12 before 0.14.0).
RLX.LIB_VERSION = "0.33.1"

local RES = lsmp.getResourceName()
local SERVER = lsmp.onClient ~= nil
local results, abandoned = {}, {}
local nextId = 0

-- LS:MP carries tables that are lists (keys 1..n) or maps (text keys) only.
-- For the functions below, a table like { [3] = ..., [0] = ... } (outfits,
-- table by component) is sent with its number keys as text ("3", "0"): RLX reads both.
local PORTABLE = { setOutfit = true, playSyncScene = true }

local function portable(v, depth)
  if type(v) ~= "table" or depth > 24 or getmetatable(v) ~= nil then return v end
  local n, list = #v, true
  for k in pairs(v) do
    if not (math.type(k) == "integer" and k >= 1 and k <= n) then list = false; break end
  end
  local out = {}
  for k, x in pairs(v) do out[list and k or (type(k) == "string" and k or tostring(k))] = portable(x, depth + 1) end
  return out
end

local function pack(...)
  local t = { n = select("#", ...) }
  for i = 1, t.n do
    local v = select(i, ...)
    if v ~= nil then t["a" .. i] = v end
  end
  return t
end
-- LS:MP refuses tables with holes ({ [3] = ..., [11] = ... }) between
-- resources: their number keys become texts ("11").
local function wireSafe(v)
  if type(v) ~= "table" or v == lsmp.null then return v end
  local n, count, list = #v, 0, true
  for k in pairs(v) do
    count = count + 1
    if math.type(k) ~= "integer" or k < 1 or k > n then list = false end
  end
  list = list and count == n
  local out = {}
  for k, x in pairs(v) do out[(list or type(k) ~= "number") and k or tostring(k)] = wireSafe(x) end
  return out
end

local function unpackArgs(t)
  if type(t) ~= "table" then return end
  local n = math.tointeger(t.n) or 0
  local out = {}
  for i = 1, n do
    local v = t["a" .. i]
    if v == lsmp.null then v = nil end
    out[i] = v
  end
  return table.unpack(out, 1, n)
end

local function inHostThread()
  local co, main = coroutine.running()
  return co ~= nil and not main and coroutine.isyieldable()
end

local function onReply(id, reply)
  if abandoned[id] then abandoned[id] = nil; return end
  results[id] = reply
end
lsmp.on("rlx:res:" .. RES, onReply)

-------------------------------------------------------------------------
-- Server: proving to rlx which resource this is (server/rights.lua of rlx).
-- LS:MP says which resource owns a call name: registering a name nobody can
-- guess is a proof. rlx answers, to us alone, with a private channel.
-------------------------------------------------------------------------

local channel = nil   -- the private channel, once open
local early = {}      -- [proof] = the call going on before it is open

local function hex(n) return (lsmp.randomBytes(n):gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end

local function ownerOf(name)
  local ok, r = pcall(lsmp.onCall, name, function() end)
  if ok then
    if type(r) == "function" then pcall(r) end
    return nil
  end
  local _, to = tostring(r):find("'" .. name .. "' is already handled by resource '", 1, true)
  return to and tostring(r):sub(to + 1):match("^([^']+)'") or nil
end

local function sameValue(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return tostring(a) == tostring(b) end
  for k, v in pairs(a) do if not sameValue(v, b[k]) then return false end end
  for k, v in pairs(b) do if a[k] == nil and v ~= nil then return false end end
  return true
end

local function hello()
  local name = "rlx:cb:" .. hex(16)
  local off
  off = lsmp.onCall(name, function(source, secret)
    if source ~= nil or type(secret) ~= "string" or not secret:match("^%x+$") then return end
    -- Anybody could call this name: a channel that is not rlx's is refused.
    if ownerOf("rlx:ch:" .. secret) ~= "rlx" then return end
    if type(off) == "function" then pcall(off) end
    lsmp.on("rlx:res:" .. secret, onReply)
    channel = secret
  end)
  lsmp.emit("rlx:hello", name)
end

if SERVER and RES ~= "rlx" then
  -- rlx reads a call back to us: did we really send exactly this?
  lsmp.on("rlx:confirm", function(proof, fn, args)
    local c = early[proof]
    if c and c.fn == fn and sameValue(c.args, args) then c.off = lsmp.onCall(proof .. ":ok", function() end) end
  end)
  lsmp.on("resourceStop", function(name) if name == "rlx" then channel = nil end end)
  lsmp.on("resourceStart", function(name) if name == "rlx" and not channel then hello() end end)
  hello()
end

-- Sends a call to rlx (the answer comes to onReply). false and the error if it cannot leave.
local function send(id, fn, args)
  if channel then return pcall(lsmp.emit, "rlx:req:" .. channel, id, fn, args) end
  if not SERVER or RES == "rlx" then return pcall(lsmp.emit, "rlx:req", RES, id, fn, args) end
  local proof = "rlx:p:" .. hex(16)
  local c = { fn = fn, args = args }
  early[proof] = c
  local off = lsmp.onCall(proof, function() end)
  local ok, err = pcall(lsmp.emit, "rlx:req", RES, id, fn, args, proof)
  early[proof] = nil
  if type(off) == "function" then pcall(off) end
  if type(c.off) == "function" then pcall(c.off) end
  return ok, err
end
-- The same without an answer (the verdict of a hook, the result of a player method).
local function tell(fn, ...)
  nextId = nextId + 1
  abandoned[nextId] = true
  local ok, err = send(nextId, fn, pack(...))
  abandoned[nextId] = nil
  return ok, err
end

-- Bridge self-test when the server starts (see server/main.lua of rlx).
lsmp.on("rlx:probe", function() lsmp.emit("rlx:probeAck", RES, RLX.LIB_VERSION) end)

-- Hot reload of rlx (LS:MP development mode): what this
-- resource registered with it (points, items, hooks, commands, targets,
-- jobs...) is remembered here and sent again by itself when rlx restarts.
local REPLAY = {
  declareRights = true,
  addPoint = true, addBlip = true, registerUsableItem = true, registerHook = true, registerPlayerMethod = true,
  registerCommand = true, registerClientCommand = true, registerJobAction = true, addTarget = true,
  registerStash = true, registerJob = true, registerGang = true, registerItem = true, registerAccount = true,
  registerStatus = true, registerLicense = true, registerSociety = true, registerProvider = true, registerKeyAction = true,
  addDecal = true, addProp = true, addCron = true, addScreen = true, addPed = true, addZoneTrigger = true, addRecipe = true, addCraftingBench = true,
  registerShop = true, registerMoneyReason = true, addPropertyInterior = true, declareResource = true, registerReportCategory = true, require = true, defineObject = true,
}
local UNDO = { removePoint = "addPoint", removeBlip = "addBlip", removeTarget = "addTarget", unregisterJobAction = "registerJobAction", removeDecal = "addDecal", removeProp = "addProp", removeCron = "addCron", removeScreen = "addScreen", removePed = "addPed", removeZoneTrigger = "addZoneTrigger", removeRecipe = "addRecipe", removeCraftingBench = "addCraftingBench", removeShop = "registerShop" }
local replayList, replayIndex = {}, {}

local function remember(fn, ...)
  -- Most calls are neither: nothing to build for them.
  if not UNDO[fn] and not REPLAY[fn] then return end
  local a1 = (...)
  local id = type(a1) == "table" and (rawget(a1, "id") or rawget(a1, "name")) or a1
  local key = fn .. ":" .. tostring(id)
  if UNDO[fn] then replayIndex[UNDO[fn] .. ":" .. tostring(id)] = nil; return end
  if not replayIndex[key] then replayList[#replayList + 1] = key end
  replayIndex[key] = { fn = fn, args = pack(...) }
end

-- The last failure of a call to RLX from this resource: RLX.GetLastError()
-- returns its stable code ("not_enough_money", "inventory_full"...) and its
-- message. Each call starts with no error.
local lastCode, lastMessage = nil, nil
local function failed(code, message)
  lastCode, lastMessage = code, message
  return nil, message
end
-- The stable code and the message of the last failed call to RLX from this resource (nil after a success).
function RLX.GetLastError() return lastCode, lastMessage end

-- Calls a function of the rlx resource (same side). Returns its two
-- results, or nil and the error.
-- A name of several languages sent to rlx ({ en = "Scrap metal", fr = "Ferraille" }
-- in an item, a job, a point...) gets the translations of this resource's own
-- Labels.<code>: rlx picks the server's language among them.
local function isLabelTable(v)
  if type(v.en) ~= "string" then return false end
  for k, x in pairs(v) do
    if type(k) ~= "string" or not k:match("^%l%l$") or type(x) ~= "string" then return false end
  end
  return true
end
local function addLabels(v, depth)
  if depth > 6 or type(v) ~= "table" then return end
  if isLabelTable(v) then
    for code, dict in pairs(Labels) do
      if type(code) == "string" and code:match("^%l%l$") and type(dict) == "table" and v[code] == nil and type(dict[v.en]) == "string" then
        v[code] = dict[v.en]
      end
    end
    return
  end
  for _, x in pairs(v) do if type(x) == "table" then addLabels(x, depth + 1) end end
end

local function request(fn, ...)
  remember(fn, ...)
  lastCode, lastMessage = nil, nil
  nextId = nextId + 1
  local id = nextId
  local args = pack(...)
  if type(Labels) == "table" and next(Labels) ~= nil then
    for k, v in pairs(args) do if k ~= "n" and type(v) == "table" then addLabels(v, 0) end end
  end
  if PORTABLE[fn] then for k, v in pairs(args) do if k ~= "n" then args[k] = portable(v, 0) end end end
  local ok, err = send(id, fn, args)
  if not ok then
    lsmp.warn("[RLX] " .. fn .. ": " .. tostring(err))
    return failed("send_failed", tostring(err))
  end
  local reply = results[id]
  if reply == nil then
    local state = lsmp.getResourceState("rlx")
    if state ~= "started" and state ~= "starting" then
      lsmp.warn("[RLX] the rlx resource is not started (" .. tostring(state) .. "): " .. fn)
      return failed("rlx_unavailable", "rlx absent")
    end
    if not inHostThread() then
      abandoned[id] = true
      lsmp.warn("[RLX] " .. fn .. " waits for an answer: call it from a handler or lsmp.createThread")
      return failed("no_coroutine", "not in a coroutine")
    end
    local waited = 0
    -- Up to 5 min: a menu or an input is waiting for the player.
    while results[id] == nil and waited < 300000 do
      lsmp.wait(waited < 100 and 0 or 20)
      waited = waited + (waited < 100 and 1 or 20)
    end
    reply = results[id]
    if reply == nil then
      abandoned[id] = true
      return failed("timeout", "timeout")
    end
  end
  results[id] = nil
  if not reply.ok then
    lsmp.warn("[RLX] " .. fn .. ": " .. tostring(reply.err))
    return failed(reply.code ~= lsmp.null and reply.code or "exception", reply.err)
  end
  local r1, r2 = reply.r1, reply.r2
  if r1 == lsmp.null then r1 = nil end
  if r2 == lsmp.null then r2 = nil end
  if (r1 == nil or r1 == false) and r2 ~= nil then
    lastCode, lastMessage = reply.code ~= lsmp.null and reply.code or "error", r2
  end
  return r1, r2
end

RLX.Request = request

-- rlx has just (re)started while this resource was running: send it
-- again everything we had registered, in order.
local rlxStopped = false
lsmp.on("resourceStop", function(name) if name == "rlx" then rlxStopped = true end end)
lsmp.on("resourceStart", function(name)
  if name ~= "rlx" or RES == "rlx" or not rlxStopped or #replayList == 0 then return end
  rlxStopped = false
  lsmp.createThread(function()
    for _, key in ipairs(replayList) do
      local r = replayIndex[key]
      if r then request(r.fn, unpackArgs(r.args)) end
    end
    lsmp.emit("rlx:replayed", RES)
  end)
end)

-------------------------------------------------------------------------
-- Languages: the server's language (Config.Locale of rlx), your texts
-- (locales/<code>.lua: Locales.<code>), the names of your config
-- ({ en = "Bread", fr = "Pain" }, or translated in Labels.<code> by their
-- English text) and the server owner's own texts (rlx/locales/custom.lua).
-------------------------------------------------------------------------
local cachedLang, customCache = nil, nil
local function currentLang()
  if not cachedLang then
    cachedLang = (SERVER and request("getConfig", "Locale") or request("getLocale")) or "en"
  end
  return cachedLang
end
-- The texts the server owner changed for this resource (asked once).
local function custom()
  if customCache == nil then
    local c = request("getCustomTexts", RES)
    customCache = type(c) == "table" and c or false
  end
  return customCache or {}
end

-- Singular for these numbers, plural otherwise ("{1|item|items}").
local ONE = { fr = function(n) return math.abs(n) < 2 end, pt = function(n) return math.abs(n) < 2 end }
local function format(s, args, lang)
  s = tostring(s)
  s = s:gsub("{(%d+)|([^|{}]*)|([^|{}]*)}", function(i, one, other)
    local n = tonumber(args[tonumber(i)]) or 0
    local f = ONE[lang]
    return (f and f(n) or (not f and n == 1)) and one or other
  end)
  return (s:gsub("{(%d+)}", function(i)
    local v = args[tonumber(i)]
    return v == nil and "" or tostring(v)
  end))
end

local function isLocalized(v)
  if type(v) ~= "table" or type(v.en) ~= "string" then return false end
  for k, x in pairs(v) do
    if type(k) ~= "string" or not k:match("^%l%l$") or type(x) ~= "string" then return false end
  end
  return true
end

-- Every name met by RLX.Localize (for rlx locales: which ones a language misses).
local seenLabels = {}
local function label(v, lang)
  seenLabels[v.en] = v
  local cl = custom().labels
  cl = type(cl) == "table" and cl[lang]
  if type(cl) == "table" and type(cl[v.en]) == "string" then return cl[v.en] end
  if type(v[lang]) == "string" then return v[lang] end
  local dict = type(Labels) == "table" and Labels[lang]
  if type(dict) == "table" and type(dict[v.en]) == "string" then return dict[v.en] end
  return v.en
end

-- Labels in several languages: { en = "Bread", fr = "Pain" } becomes the text
-- of the server's language, in place (a language missing from the table is
-- looked for in Labels.<code> of your locales, by the English name). Call it at
-- the end of your config: RLX.Localize(MyConfig). Returns the table.
function RLX.Localize(t, lang)
  lang = lang or currentLang()
  if isLocalized(t) then return label(t, lang) end
  local function walk(x, depth)
    if depth > 12 then return end
    for k, v in pairs(x) do
      if isLocalized(v) then x[k] = label(v, lang)
      elseif type(v) == "table" then walk(v, depth + 1) end
    end
  end
  if type(t) == "table" then walk(t, 0) end
  return t
end

-- A translation function for your resource's texts, in the server's language:
--   Locales = { en = { hello = "Hello {1}", items = "{1} {1|item|items}" }, fr = { ... } }
--   local T = RLX.Translator(Locales)
--   T("hello", name)  -- {1}, {2}... are replaced by the arguments; English if missing.
-- The server owner's texts (rlx/locales/custom.lua) come first.
local translated = {}
function RLX.Translator(texts)
  translated[#translated + 1] = texts
  return function(key, ...)
    local lang = currentLang()
    local own = custom().texts or {}
    local s = (own[lang] and own[lang][key])
      or (texts[lang] and texts[lang][key])
      or (own.en and own.en[key])
      or (texts.en and texts.en[key])
      or key
    return format(s, table.pack(...), lang)
  end
end

-- A number with the separators of the server's language ("1,234" in English, "1 234" in French).
function RLX.FormatNumber(n, decimals) return request("formatNumber", n, decimals) end

-- rlx restarted: its language and the owner's texts may have changed.
lsmp.on("resourceStart", function(name) if name == "rlx" and RES ~= "rlx" then cachedLang, customCache = nil, nil end end)
-- The server owner changed the language in LSAdmin (lsmp.config): asked again.
lsmp.on("rlx:configChanged", function(key) if key == "Locale" then cachedLang = nil end end)

-- What this resource's translations miss, for rlx locales (server side, after its
-- start, and again when rlx restarts).
if SERVER then
  local function sendReport()
    local sets = {}
    for _, t in ipairs(translated) do sets[t] = true end
    if type(Locales) == "table" then sets[Locales] = true end
    local langs = {}
    for _, l in ipairs(request("getLocales") or {}) do langs[l.code] = true end
    local report = { texts = 0, languages = {}, labels = { total = 0, missing = {} } }
    local function marks(s)
      local seen, m = {}, {}
      for i in tostring(s):gmatch("{(%d+)") do if not seen[i] then seen[i] = true; m[#m + 1] = i end end
      table.sort(m)
      return table.concat(m, ",")
    end
    for set in pairs(sets) do
      if type(set.en) == "table" then
        for code in pairs(set) do if type(code) == "string" and code:match("^%l%l$") then langs[code] = true end end
        for key, en in pairs(set.en) do
          report.texts = report.texts + 1
          for code in pairs(langs) do
            if code ~= "en" then
              local l = report.languages[code] or { missing = {}, values = {} }
              report.languages[code] = l
              local v = type(set[code]) == "table" and set[code][key]
              if v == nil then l.missing[#l.missing + 1] = key
              elseif marks(v) ~= marks(en) then l.values[#l.values + 1] = key end
            end
          end
        end
      end
    end
    for code in pairs(langs) do
      if code ~= "en" then
        report.languages[code] = report.languages[code] or { missing = {}, values = {} }
        local miss = {}
        for en, v in pairs(seenLabels) do
          local dict = type(Labels) == "table" and Labels[code]
          if type(v[code]) ~= "string" and not (type(dict) == "table" and dict[en]) then miss[#miss + 1] = en end
        end
        table.sort(miss)
        report.labels.missing[code] = miss
      end
    end
    -- Every name met, and what each language already calls it (for a template).
    report.labels.names, report.labels.translations = {}, {}
    for en, v in pairs(seenLabels) do
      report.labels.total = report.labels.total + 1
      report.labels.names[#report.labels.names + 1] = en
      for code, text in pairs(v) do
        if code ~= "en" and type(text) == "string" then
          report.labels.translations[code] = report.labels.translations[code] or {}
          report.labels.translations[code][en] = text
        end
      end
    end
    for code, dict in pairs(type(Labels) == "table" and Labels or {}) do
      if type(dict) == "table" then
        report.labels.translations[code] = report.labels.translations[code] or {}
        for en, text in pairs(dict) do if seenLabels[en] then report.labels.translations[code][en] = text end end
      end
    end
    table.sort(report.labels.names)
    -- The English texts, so a template can be written for a new language.
    local en = {}
    for set in pairs(sets) do if type(set.en) == "table" then for k, v in pairs(set.en) do en[k] = v end end end
    report.english = en
    local translations = {}
    for set in pairs(sets) do
      for code, t in pairs(set) do
        if type(t) == "table" and code ~= "en" then
          translations[code] = translations[code] or {}
          for k, v in pairs(t) do translations[code][k] = v end
        end
      end
    end
    report.translations = translations
    request("reportLocales", report)
  end
  lsmp.createThread(function() lsmp.wait(3000); sendReport() end)
  lsmp.on("resourceStart", function(name)
    if name == "rlx" and RES ~= "rlx" then lsmp.createThread(function() lsmp.wait(3000); sendReport() end) end
  end)
end

-- Listen to a framework event: RLX.On("playerLoaded", function(source) end)
function RLX.On(name, fn) return lsmp.on("rlx:" .. name, fn) end

-------------------------------------------------------------------------
-- States: small values every client sees (LS:MP meta), with change events
-------------------------------------------------------------------------
-- Server:  RLX.SetGlobalState("event", "carnival")
--          RLX.SetPlayerState(source, "phone", "555-0142")
--          RLX.SetEntityState(netId, "fuel", 0.75)
-- Client:  its own player and the entities it simulates (never trusted:
--          keys "rlx:..." and those of RLX.ProtectState are server-only).
-- Both:    RLX.GetGlobalState(key), RLX.GetPlayerState(id, key), RLX.GetEntityState(netId, key)
--          RLX.OnStateChange("player", "phone", function(target, value, key, source) end)
-- Not saved: they live as long as the player / entity / server session.
local function noNull(v) if v == lsmp.null then return nil end return v end
-- A state value shared by the whole server.
function RLX.GetGlobalState(key) return noNull(lsmp.getGlobalMeta(key)) end
-- A state value of a player, visible to every client.
function RLX.GetPlayerState(id, key) return noNull(lsmp.getPlayerMeta(id, key)) end
-- A state value of an entity (by netId), set by the server or its owner.
function RLX.GetEntityState(netId, key) return noNull(lsmp.getEntityMeta(netId, key)) end
-- Sets a state value of a player, visible to every client.
function RLX.SetPlayerState(id, key, value) return lsmp.setPlayerMeta(id, key, value) end
-- Sets a state value of an entity (by netId), visible to every client.
function RLX.SetEntityState(netId, key, value) return lsmp.setEntityMeta(netId, key, value) end
-- scope: "global", "player", "entity" (nil: all); key: one key (nil: all).
-- Returns a function that stops listening.
function RLX.OnStateChange(scope, key, fn)
  if type(key) == "function" then fn, key = key, nil end
  local filter = {}
  if scope ~= nil then filter.scope = scope end
  if key ~= nil then filter.key = key end
  return lsmp.on("metaChange", function(sc, target, k, value, source)
    local ok, err = pcall(fn, noNull(target), noNull(value), k, noNull(source), sc)
    if not ok then lsmp.warn("[" .. RES .. "] state " .. tostring(k) .. ": " .. tostring(err)) end
  end, filter)
end

-------------------------------------------------------------------------
-- Zones: sphere, box (rotated) or polygon, with enter / exit
-------------------------------------------------------------------------
--   local zone = RLX.AddZone({
--     type = "box", coords = { x = 215.0, y = -810.0, z = 30.0 }, size = { x = 10, y = 6, z = 4 }, heading = 30,
--     -- type = "sphere", coords, radius = 5
--     -- type = "poly", points = { { x, y }, ... }, minZ = 25, maxZ = 40
--     onEnter = function(zone) end, onExit = function(zone) end,  -- server: (source, zone)
--     inside = function(zone) end,   -- client: every frame while inside
--     dimension = 0, debug = true,   -- debug: drawn (client)
--   })
--   zone:contains(coords), zone:remove(); zone.isInside (client), zone.players (server: { [source] = true }).
-- Checked by this resource itself (every 150 ms on the client, 500 ms on the
-- server, or def.interval).
local zones, zoneAuto, zoneLoop, zoneTick = {}, 0, false, false

local function xyz(v)
  if v == nil then return nil end
  local ok, x, y, z = pcall(function() return v.x or v[1], v.y or v[2], v.z or v[3] end)
  if not ok or tonumber(x) == nil or tonumber(y) == nil then return nil end
  return tonumber(x) + 0.0, tonumber(y) + 0.0, (tonumber(z) or 0.0) + 0.0
end

local function zoneContains(z, x, y, h)
  if x < z.minX or x > z.maxX or y < z.minY or y > z.maxY or h < z.minZ or h > z.maxZ then return false end
  if z.type == "sphere" then
    local dx, dy, dz = x - z.cx, y - z.cy, h - z.cz
    return dx * dx + dy * dy + dz * dz <= z.r2
  end
  local inside, pts = false, z.points
  local j = #pts
  for i = 1, #pts do
    local xi, yi, xj, yj = pts[i].x, pts[i].y, pts[j].x, pts[j].y
    if ((yi > y) ~= (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi) + xi) then inside = not inside end
    j = i
  end
  return inside
end

local Zone = {}
Zone.__index = Zone
function Zone:contains(coords)
  local x, y, h = xyz(coords)
  return x ~= nil and zoneContains(self, x, y, h)
end
function Zone:remove()
  if zones[self.id] ~= self then return false end
  zones[self.id] = nil
  if self.onExit then
    if SERVER then
      for src in pairs(self.players) do pcall(self.onExit, src, self) end
    elseif self.isInside then pcall(self.onExit, self) end
  end
  return true
end

local function safeZone(z, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then lsmp.warn("[" .. RES .. "] zone " .. tostring(z.id) .. ": " .. tostring(err)) end
end

local function drawZone(z)
  if z.type == "sphere" then
    pcall(drawMarker, 28, z.cx, z.cy, z.cz, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, z.r, z.r, z.r, 60, 160, 255, 70, false, false, 2, false, nil, nil, false)
    return
  end
  local pts, j = z.points, #z.points
  for i = 1, #pts do
    local a, b = pts[j], pts[i]
    pcall(drawLine, a.x, a.y, z.minZ, b.x, b.y, z.minZ, 60, 160, 255, 255)
    pcall(drawLine, a.x, a.y, z.maxZ, b.x, b.y, z.maxZ, 60, 160, 255, 255)
    pcall(drawLine, b.x, b.y, z.minZ, b.x, b.y, z.maxZ, 60, 160, 255, 255)
    j = i
  end
end

-- A copy of the list: a callback may add or remove zones.
local function zoneList()
  local out = {}
  for _, z in pairs(zones) do out[#out + 1] = z end
  return out
end

local function startZones()
  if zoneLoop then return end
  zoneLoop = true
  if SERVER then
    lsmp.on("playerLeave", function(src) for _, z in pairs(zones) do z.players[src] = nil end end)
    lsmp.createThread(function()
      while true do
        local wait = 500
        if next(zones) then
          local pos = {}
          for _, src in ipairs(lsmp.getPlayers() or {}) do
            local ped = lsmp.getPlayerPed(src)
            local c = ped and lsmp.getEntityCoords(ped)
            if c then pos[src] = { c.x, c.y, c.z, lsmp.getPlayerDimension(src) } end
          end
          for _, z in ipairs(zoneList()) do
            wait = math.min(wait, z.interval or 500)
            for src, p in pairs(pos) do
              if zones[z.id] ~= z then break end
            local inside = (z.dimension == nil or z.dimension == p[4]) and zoneContains(z, p[1], p[2], p[3])
              if inside and not z.players[src] then
                z.players[src] = true
                if z.onEnter then safeZone(z, z.onEnter, src, z) end
              elseif not inside and z.players[src] then
                z.players[src] = nil
                if z.onExit then safeZone(z, z.onExit, src, z) end
              end
            end
            for src in pairs(z.players) do
              if not pos[src] then z.players[src] = nil end
            end
          end
        end
        lsmp.wait(wait)
      end
    end)
  else
    lsmp.createThread(function()
      while true do
        local wait = 150
        if next(zones) then
          local c = getEntityCoords(playerPedId(), true)
          local okD, dim = pcall(lsmp.getPlayerDimension, lsmp.getLocalPlayer())
          for _, z in ipairs(zoneList()) do
            wait = math.min(wait, z.interval or 150)
            local inside = (z.dimension == nil or not okD or z.dimension == dim) and zoneContains(z, c.x, c.y, c.z)
            if zones[z.id] == z and inside ~= z.isInside then
              z.isInside = inside
              if inside and z.onEnter then safeZone(z, z.onEnter, z)
              elseif not inside and z.onExit then safeZone(z, z.onExit, z) end
            end
          end
        end
        lsmp.wait(wait)
      end
    end)
  end
end

local function startZoneTick()
  if zoneTick or SERVER then return end
  zoneTick = true
  lsmp.onTick(function()
    for _, z in ipairs(zoneList()) do
      if z.debug then drawZone(z) end
      if z.inside and z.isInside then safeZone(z, z.inside, z) end
    end
  end)
end

function RLX.AddZone(def)
  if type(def) ~= "table" then return nil, "zone definition expected" end
  local z = setmetatable({}, Zone)
  z.type = tostring(def.type or (def.points and "poly") or (def.size and "box") or "sphere")
  z.onEnter, z.onExit, z.inside = def.onEnter, def.onExit, def.inside
  z.dimension = def.dimension and math.tointeger(tonumber(def.dimension)) or nil
  z.debug = def.debug == true
  z.interval = tonumber(def.interval)
  z.data = def.data
  z.players, z.isInside = {}, false
  local cx, cy, cz = xyz(def.coords)
  if z.type == "sphere" then
    local r = tonumber(def.radius)
    if not cx or not r or r <= 0 then return nil, "sphere: coords and radius expected" end
    z.cx, z.cy, z.cz, z.r, z.r2 = cx, cy, cz, r, r * r
    z.minX, z.maxX, z.minY, z.maxY, z.minZ, z.maxZ = cx - r, cx + r, cy - r, cy + r, cz - r, cz + r
  else
    local pts = {}
    if z.type == "box" then
      local sx, sy, sz = xyz(def.size)
      if not cx or not sx then return nil, "box: coords and size expected" end
      local a = math.rad(tonumber(def.heading) or 0.0)
      local co, si = math.cos(a), math.sin(a)
      for _, k in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
        local lx, ly = k[1] * sx / 2, k[2] * sy / 2
        pts[#pts + 1] = { x = cx + lx * co - ly * si, y = cy + lx * si + ly * co }
      end
      local hz = (sz and sz > 0) and sz / 2 or 2.0
      z.minZ, z.maxZ = tonumber(def.minZ) or (cz - hz), tonumber(def.maxZ) or (cz + hz)
    elseif z.type == "poly" then
      for _, p in ipairs(type(def.points) == "table" and def.points or {}) do
        local x, y = xyz(p)
        if x then pts[#pts + 1] = { x = x, y = y } end
      end
      if #pts < 3 then return nil, "poly: 3 points or more expected" end
      z.minZ, z.maxZ = tonumber(def.minZ) or -1000.0, tonumber(def.maxZ) or 5000.0
    else
      return nil, "zone type: sphere, box or poly"
    end
    z.points = pts
    z.minX, z.maxX, z.minY, z.maxY = math.huge, -math.huge, math.huge, -math.huge
    for _, p in ipairs(pts) do
      z.minX, z.maxX = math.min(z.minX, p.x), math.max(z.maxX, p.x)
      z.minY, z.maxY = math.min(z.minY, p.y), math.max(z.maxY, p.y)
    end
  end
  if def.id == nil then zoneAuto = zoneAuto + 1; z.id = RES .. "_zone" .. zoneAuto else z.id = tostring(def.id) end
  if zones[z.id] then zones[z.id]:remove() end
  zones[z.id] = z
  startZones()
  if z.debug or z.inside then startZoneTick() end
  return z
end
function RLX.GetZone(id) return zones[tostring(id)] end
function RLX.RemoveZone(id) local z = zones[tostring(id)]; return z ~= nil and z:remove() end

-------------------------------------------------------------------------
-- Settings from LSAdmin (lsmp.config), on both sides
-------------------------------------------------------------------------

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

local function configApi()
  local ok, c = pcall(function() return lsmp.config end)
  if ok and type(c) == "table" and type(c.keys) == "function" and type(c.get) == "function" then return c end
  return nil
end

local configUses = {}

-- What this resource's settings from LS:MP did, for rlx doctor (server).
local function reportConfig()
  if not SERVER then return end
  local applied, refused = {}, {}
  for _, use in ipairs(configUses) do
    for key in pairs(use.layer.applied) do applied[#applied + 1] = key .. " = " .. ConfigLayer.show(use.values[key]) end
    for key, why in pairs(use.layer.refused) do refused[#refused + 1] = key .. " (" .. why .. ")" end
    for key, why in pairs(use.rejected) do if not use.layer.refused[key] then refused[#refused + 1] = key .. " (" .. why .. ")" end end
  end
  table.sort(applied)
  table.sort(refused)
  lsmp.emit("rlx:configReport", RES, { applied = applied, refused = refused })
end

local function rebuildUse(use)
  local entries = {}
  for key, value in pairs(use.values) do entries[#entries + 1] = { key = key, root = use.tables, path = key, value = value } end
  use.layer.rebuild(entries)
end

-- The settings of this resource given through LS:MP (LSAdmin, Resources >
-- Config; "config" in resources.json; config set -r <resource>) laid over
-- your tables, without editing your files:
--   RLX.UseConfig({ Shops = Shops, ShopsConfig = ShopsConfig }, function(key, value) ... end)
-- "ShopsConfig.maxPerPurchase" = 20 changes a value (same type), "Shops.superette.items"
-- = a JSON list replaces a list, "Shops.mystore" = a JSON object adds a shop. The tables
-- are changed in place; onChange(key, value) runs after each change made while
-- running (value nil: the files' value is back). Returns the number of settings laid.
function RLX.UseConfig(tables, onChange)
  if type(tables) ~= "table" then return nil, "a table of your settings expected" end
  if onChange ~= nil and type(onChange) ~= "function" then return nil, "onChange: a function expected" end
  local c = configApi()
  if not c then return 0 end
  local use = { tables = tables, onChange = onChange, layer = ConfigLayer.new(), values = {}, rejected = {} }
  configUses[#configUses + 1] = use
  local okK, keys = pcall(c.keys)
  for _, key in ipairs(okK and type(keys) == "table" and keys or {}) do
    local okV, value = pcall(c.get, key)
    if type(key) == "string" and okV and value ~= nil and value ~= lsmp.null then use.values[key] = value end
  end
  rebuildUse(use)
  local n = 0
  for key in pairs(use.values) do
    if use.layer.applied[key] then n = n + 1 elseif not use.layer.refused[key] then use.values[key] = nil end
  end
  for key, why in pairs(use.layer.refused) do lsmp.warn("[RLX] setting " .. key .. " refused: " .. why) end
  if #configUses == 1 then
    lsmp.on("configChange", function(key, value)
      if type(key) ~= "string" then return end
      if value == lsmp.null then value = nil end
      for _, u in ipairs(configUses) do
        local previous = u.values[key]
        u.values[key], u.rejected[key] = value, nil
        rebuildUse(u)
        if value ~= nil and not u.layer.applied[key] then
          local why = u.layer.refused[key]
          u.values[key] = previous
          rebuildUse(u)
          if why then
            u.rejected[key] = why
            lsmp.log("[RLX] setting " .. key .. " refused: " .. why .. " (the current value stays)")
          end
        elseif value ~= nil or previous ~= nil then
          if u.onChange then
            local ok, err = pcall(u.onChange, key, value)
            if not ok then lsmp.warn("[" .. RES .. "] RLX.UseConfig: " .. tostring(err)) end
          end
        end
      end
      reportConfig()
    end)
  end
  reportConfig()
  return n
end

if SERVER then
  -------------------------------------------------------------------------
  -- Server: LS:MP capabilities
  -------------------------------------------------------------------------

  -- The capabilities this resource declares in its manifest.json must still
  -- be granted: the server owner can take one away in the LS:MP admin panel,
  -- and the functions that need it then fail without a word in the game.
  -- Said once in the console when the resource starts.
  local function checkCapabilities()
    local ok, missing = pcall(function()
      local has = lsmp.perms.hasCapability
      if type(has) ~= "function" then return nil end
      local man = lsmp.json.decode(lsmp.readResourceFile("manifest.json") or "")
      local caps = type(man) == "table" and man.capabilities
      if type(caps) ~= "table" then return nil end
      local out = {}
      if #caps > 0 then
        for _, c in ipairs(caps) do if not has(c) then out[#out + 1] = c end end
      else
        for c, why in pairs(caps) do if not has(c) then out[#out + 1] = c .. " (" .. tostring(why) .. ")" end end
      end
      table.sort(out)
      return out
    end)
    if ok and missing and #missing > 0 then
      lsmp.warn("[RLX] " .. RES .. ": not granted by the server, these features will not work: " .. table.concat(missing, "; ")
        .. ". Grant them in the admin panel: Resources > " .. RES .. " > Permissions.")
    end
  end
  RLX.CheckCapabilities = checkCapabilities
  checkCapabilities()

  -- The version of this library, told to rlx (`rlx compat`); again when rlx restarts.
  -- The RLX a resource needs: RLX.Require("0.32.0").
  if RES ~= "rlx" then request("declareResource", { name = RES, lib = RLX.LIB_VERSION }) end

  -------------------------------------------------------------------------
  -- Server: players
  -------------------------------------------------------------------------

  -- Fields read live: xPlayer.job, xPlayer.accounts, xPlayer.inventory...
  local FIELDS = {
    job = true, gang = true, accounts = true, inventory = true, metadata = true, name = true,
    coords = true, group = true, maxWeight = true, firstname = true, lastname = true,
    dob = true, sex = true, height = true, loadout = true, licenses = true, statuses = true, vars = true,
  }

  -- Several changes, all or nothing: money, items, stashes, companies, vehicles, homes and
  -- your own tables.
  --   local ok, why = RLX.Transaction(function(tx)
  --     tx.removeMoney(source, 500, "shop")
  --     tx.addItem(source, "bread", 2)
  --   end)
  -- fn only lists the steps; rlx then does them all in one go, or none of them.
  -- fn returns false, "reason": cancelled. Returns true and { plate, queries... }, or false and the reason.
  function RLX.Transaction(fn)
    local steps = {}
    local tx = setmetatable({}, {
      __index = function(t, name)
        local step = function(first, ...)
          -- tx.addMoney(...) and tx:addMoney(...)
          if first == t then steps[#steps + 1] = { fn = name, a = pack(...) }
          else steps[#steps + 1] = { fn = name, a = pack(first, ...) } end
        end
        rawset(t, name, step)
        return step
      end,
    })
    local ok, go, why = pcall(fn, tx)
    if not ok then
      lsmp.warn("[RLX] Transaction: " .. tostring(go))
      failed("exception", tostring(go))
      return false, tostring(go)
    end
    if go == false then
      failed("cancelled", why)
      return false, why
    end
    if #steps == 0 then return true, {} end
    local done, info = request("transaction", steps)
    if not done then return false, info end
    return true, info
  end

  local function makePlayer(s)
    local src = s.source
    local proxy = { source = src, playerId = src, charId = s.charId, citizenid = s.citizenid, identifier = s.citizenid }
    return setmetatable(proxy, {
      __index = function(t, k)
        if FIELDS[k] then return (request("playerField", src, k)) end
        if type(k) ~= "string" then return nil end
        -- A method: works with . and with :
        local method = function(first, ...)
          if first == t then return request("player", src, k, ...) end
          return request("player", src, k, first, ...)
        end
        rawset(t, k, method)
        return method
      end,
      __tostring = function() return "xPlayer(" .. src .. ", " .. tostring(s.citizenid) .. ")" end,
    })
  end

  -- The loaded player (character chosen), or nil.
  function RLX.GetPlayer(source)
    local s = request("getPlayer", source)
    return s and makePlayer(s) or nil
  end
  RLX.GetPlayerFromId = RLX.GetPlayer

  function RLX.GetPlayerFromCitizenId(citizenid)
    local src = request("getPlayerFromCitizenId", citizenid)
    return src and RLX.GetPlayer(src) or nil
  end
  RLX.GetPlayerFromIdentifier = RLX.GetPlayerFromCitizenId

  function RLX.GetPlayerFromCharId(charId)
    local src = request("getPlayerFromCharId", charId)
    return src and RLX.GetPlayer(src) or nil
  end

  -- Summaries { source, charId, citizenid, name, job, jobGrade, onDuty, gang }.
  function RLX.GetPlayers() return request("getPlayers") or {} end

  -- The sources of a job's players (on duty only if onDutyOnly).
  function RLX.GetPlayersByJob(job, onDutyOnly) return request("getPlayersByJob", job, onDutyOnly == true) or {} end

  -- The xPlayers, filtered ("job", "gang") or all.
  function RLX.GetExtendedPlayers(key, value)
    local out = {}
    for _, s in ipairs(RLX.GetPlayers()) do
      if key == nil or (key == "job" and s.job == value) or (key == "gang" and s.gang == value) then
        out[#out + 1] = makePlayer(s)
      end
    end
    return out
  end

  -- Is a character in game for this player?
  function RLX.IsPlayerLoaded(source) return request("isLoaded", source) == true end
  function RLX.Notify(source, text, kind, durationMs) return request("notify", source, text, kind, durationMs) end
  RLX.ShowNotification = RLX.Notify
  function RLX.HasPermission(source, permission) return lsmp.perms.has(source, permission) end
  function RLX.Revive(source) return request("revive", source) end
  function RLX.Logout(source) return request("logout", source) end
  function RLX.SavePlayer(source) return request("savePlayer", source) end
  function RLX.SaveAll() return request("saveAll") end
  function RLX.UseItem(source, slot) return request("useItem", source, slot) end

  -------------------------------------------------------------------------
  -- Server: registries
  -------------------------------------------------------------------------

  function RLX.RegisterJob(name, def) return request("registerJob", name, def) end
  function RLX.RegisterGang(name, def) return request("registerGang", name, def) end
  function RLX.RegisterItem(name, def) return request("registerItem", name, def) end
  function RLX.RegisterAccount(def) return request("registerAccount", def) end
  function RLX.GetJobs() return request("getJobs") or {} end
  function RLX.GetGangs() return request("getGangs") or {} end
  function RLX.GetItems() return request("getItems") or {} end
  function RLX.GetAccounts() return request("getAccounts") or {} end
  function RLX.GetJob(name) return request("getJob", name) end
  function RLX.GetGang(name) return request("getGang", name) end
  function RLX.GetItem(name) return request("getItem", name) end
  function RLX.GetConfig(key) return request("getConfig", key) end

  -- The item becomes usable: fn(source, item) with item = { slot, name,
  -- label, count, metadata... }. Up to you to remove it (xPlayer.removeItem).
  function RLX.RegisterUsableItem(name, fn)
    lsmp.on("rlx:useItem:" .. name, function(source, item) fn(source, item) end)
    return request("registerUsableItem", name)
  end

  -- Hook: fn(data) returns false (+ reason) to cancel, a table to
  -- modify, nothing to let it happen. Must not wait.
  function RLX.AddHook(name, fn)
    lsmp.on("rlx:hook:" .. name, function(id, data)
      local t0 = lsmp.nowMs()
      local ok, r, reason = pcall(fn, data)
      local ms = lsmp.nowMs() - t0
      if not ok then
        lsmp.warn("[RLX] hook " .. name .. ": " .. tostring(r))
        tell("hookResult", id, { ms = ms, res = RES })
      elseif r == false then
        tell("hookResult", id, { cancel = true, reason = reason and tostring(reason) or nil, ms = ms, res = RES })
      elseif type(r) == "table" then
        local sent, err = tell("hookResult", id, { data = wireSafe(r), ms = ms, res = RES })
        if not sent then
          lsmp.warn("[RLX] hook " .. name .. ": your changes cannot be sent (" .. tostring(err) .. "), ignored")
          tell("hookResult", id, { ms = ms, res = RES })
        end
      else
        tell("hookResult", id, { ms = ms, res = RES })
      end
    end)
    return request("registerHook", name)
  end

  -- Your own method on ALL xPlayers, usable by every resource:
  --   RLX.AddPlayerMethod("getPhoneNumber", function(xPlayer) return ... end)
  --   xPlayer.getPhoneNumber()
  -- Replace a framework method (another inventory, another bank...):
  --   RLX.OverridePlayerMethod("addItem", function(xPlayer, name, count, md) ... end)
  --   (the original: xPlayer.callOriginal("addItem", name, count, md))
  local function playerMethod(name, fn, override)
    lsmp.on("rlx:method:" .. name, function(id, source, args)
      local xPlayer = RLX.GetPlayer(source)
      local res = table.pack(pcall(fn, xPlayer, unpackArgs(args)))
      local reply
      if res[1] then
        reply = { ok = true, res = pack(table.unpack(res, 2, res.n)) }
      else
        lsmp.warn("[RLX] method " .. name .. ": " .. tostring(res[2]))
        reply = { ok = false, err = tostring(res[2]) }
      end
      if not tell("methodResult", id, reply) then
        tell("methodResult", id, { ok = false, err = "result cannot be sent" })
      end
    end)
    return request("registerPlayerMethod", name, override)
  end
  -- A new method on every xPlayer, usable by every resource: fn(xPlayer, ...). Lua resources.
  function RLX.AddPlayerMethod(name, fn) return playerMethod(name, fn, false) end
  -- Replaces a method of every xPlayer (another inventory, another bank). xPlayer.callOriginal reaches the framework's. Lua resources.
  function RLX.OverridePlayerMethod(name, fn) return playerMethod(name, fn, true) end

  -- Interaction point for all players: fn(source, action) with
  -- action "press" (or "enter" / "exit" if def.events). The server has already
  -- checked the distance and the job. Returns the point's id.
  local autoPoint = 0
  function RLX.AddPoint(def, fn)
    def = def or {}
    if def.id == nil then autoPoint = autoPoint + 1; def.id = RES .. "_" .. autoPoint end
    if fn then
      lsmp.on("rlx:point:" .. RES .. ":" .. tostring(def.id), function(source, action) fn(source, action) end)
    end
    return request("addPoint", def)
  end

  -- Zones watched by the server: told when a player enters or leaves.
  --   RLX.AddZoneTrigger({ id = "safe", coords = { x, y, z }, radius = 40 }, function(source, event) end)
  -- (box = { center, size, heading } or poly = { {x, y}, ... } with minZ / maxZ;
  -- dimension, job). event: "enter" or "exit". RLX.RemoveZoneTrigger(id).
  local autoZone = 0
  function RLX.AddZoneTrigger(def, fn)
    def = def or {}
    if def.id == nil then autoZone = autoZone + 1; def.id = "z" .. autoZone end
    if fn then
      lsmp.on("rlx:zone:" .. RES .. ":" .. tostring(def.id), function(source, event) fn(source, event) end)
    end
    return request("addZoneTrigger", def)
  end
  -- A route of checkpoints for a player, passed as the server sees them:
  --   RLX.StartRoute(source, { id = "delivery", points = { c1, c2, c3 }, radius = 6, vehicle = true,
  --     laps = 1, timeLimit = 300, kind = "ground" }, function(source, event, info) end)
  -- event: "point" { index, total, lap, time }, "finish" { time }, "fail" { reason }.
  -- RLX.StopRoute(source), RLX.GetRoute(source).
  local autoRoute = 0
  local routeHandlers = {}
  function RLX.StartRoute(source, def, fn)
    def = def or {}
    if def.id == nil then autoRoute = autoRoute + 1; def.id = "r" .. autoRoute end
    local id = tostring(def.id)
    if fn and not routeHandlers[id] then
      routeHandlers[id] = true
      lsmp.on("rlx:route:" .. RES .. ":" .. id, function(src, event, info)
        local h = routeHandlers[id]
        if type(h) == "function" then h(src, event, info) end
      end)
    end
    if fn then routeHandlers[id] = fn end
    return request("startRoute", source, def)
  end
  -- Scheduled tasks, at the server's real time (like a cron):
  --   RLX.AddCron({ id = "taxes", hour = 12, minute = 0 }, function(info) end)   -- every day at 12:00
  --   RLX.AddCron({ minute = 30 }, fn)                  -- every hour at :30
  --   RLX.AddCron({ weekday = 7, hour = 20 }, fn)       -- Sundays at 20:00 (1 = Monday)
  --   RLX.AddCron({ every = 15 }, fn)                   -- every 15 minutes
  -- info = { year, month, day, hour, minute, weekday }. RLX.RemoveCron(id).
  local autoCron = 0
  function RLX.AddCron(def, fn)
    def = def or {}
    if def.id == nil then autoCron = autoCron + 1; def.id = "c" .. autoCron end
    if fn then
      lsmp.on("rlx:cron:" .. RES .. ":" .. tostring(def.id), function(info) fn(info) end)
    end
    return request("addCron", def)
  end

  -- Job menu (F6): RLX.RegisterJobAction({ id, label, job, target, distance }, function(source, target) end).
  local autoAction = 0
  function RLX.RegisterJobAction(def, fn)
    def = def or {}
    if def.id == nil then autoAction = autoAction + 1; def.id = "a" .. autoAction end
    if fn then
      lsmp.on("rlx:jobAction:" .. RES .. ":" .. tostring(def.id), function(source, target) fn(source, target) end)
    end
    return request("registerJobAction", def)
  end

  -- Targeting (Alt, rlx_target): RLX.AddTarget({ id, label, type, models, distance, job }, function(source, info) end).
  local autoTarget = 0
  function RLX.AddTarget(def, fn)
    def = def or {}
    if def.id == nil then autoTarget = autoTarget + 1; def.id = "t" .. autoTarget end
    if fn then
      lsmp.on("rlx:target:" .. RES .. ":" .. tostring(def.id), function(source, info) fn(source, info) end)
    end
    return request("addTarget", def)
  end

  -------------------------------------------------------------------------
  -- Server: living objects (rlx/server/objects.lua)
  -------------------------------------------------------------------------

  -- One handler per event, replaced when a kind is defined again.
  local objectHandlers, spawnHandlers = {}, {}
  local function onObject(event, fn)
    if not objectHandlers[event] then
      lsmp.on(event, function(...)
        local f = objectHandlers[event]
        if not f then return end
        local ok, err = pcall(f, ...)
        if not ok then lsmp.warn("[RLX] " .. RES .. ": " .. event .. ": " .. tostring(err)) end
      end)
    end
    objectHandlers[event] = fn
  end

  -- A live object: obj.state.growth = 10 changes it for everyone (RLX.SetObjectState),
  -- obj:remove(), obj:move(coords, heading), obj:refresh(). obj.data: fixed.
  local function objectOf(snap)
    if type(snap) ~= "table" or snap.id == nil then return nil end
    local st = type(snap.state) == "table" and snap.state or {}
    local o = {
      id = snap.id, type = snap.type, owner = snap.owner, coords = snap.coords, heading = snap.heading, rotation = snap.rotation,
      dimension = snap.dimension, data = snap.data, netId = snap.netId, created = snap.created, updated = snap.updated,
    }
    o.state = setmetatable({}, {
      __index = st,
      __newindex = function(_, k, v)
        st[k] = v
        request("setObjectState", o.id, k, v)
      end,
      __pairs = function() return next, st, nil end,
    })
    -- Methods: obj:set(...) or obj.set(...).
    local function method(fn) return function(a, ...) if a == o then return fn(...) end return fn(a, ...) end end
    o.set = method(function(k, v)
      if type(k) == "table" then for key, x in pairs(k) do st[key] = x end else st[k] = v end
      return request("setObjectState", o.id, k, v)
    end)
    o.remove = method(function(by) return request("removeObject", o.id, by) end)
    o.move = method(function(coords, heading, dimension)
      local ok, err = request("moveObject", o.id, coords, heading, dimension)
      if ok then o.coords = coords; if heading ~= nil then o.heading = heading end; if dimension ~= nil then o.dimension = dimension end end
      return ok, err
    end)
    o.refresh = method(function()
      local s = request("getObject", o.id)
      if type(s) ~= "table" then return false end
      for k in pairs(st) do st[k] = nil end
      for k, v in pairs(s.state or {}) do st[k] = v end
      o.netId, o.coords, o.heading, o.dimension, o.owner = s.netId, s.coords, s.heading, s.dimension, s.owner
      return true
    end)
    return o
  end
  RLX.ObjectOf = objectOf

  -- RLX.DefineObject("plant", { model, stages, state, every = { minutes, run }, interactions = { { id, label, when, item, consume, run } }, onSpawn, onRemove })
  -- run(obj, xPlayer, source) for an interaction, run(obj) for every, onSpawn(obj), onRemove(snapshot).
  function RLX.DefineObject(name, def)
    if type(def) ~= "table" then return request("defineObject", name, def) end
    local plainDef = {}
    for k, v in pairs(def) do
      if type(v) ~= "function" and k ~= "interactions" and k ~= "every" then plainDef[k] = v end
    end
    plainDef.interactions = {}
    for i, it in ipairs(type(def.interactions) == "table" and def.interactions or {}) do
      local a = {}
      for k, v in pairs(it) do if type(v) ~= "function" then a[k] = v end end
      a.id = a.id ~= nil and tostring(a.id) or ("a" .. i)
      plainDef.interactions[i] = a
      if type(it.run) == "function" then
        local run = it.run
        onObject("rlx:objAction:" .. RES .. ":" .. tostring(name) .. ":" .. a.id, function(source, snap)
          run(objectOf(snap), RLX.GetPlayer(source), source)
        end)
      end
    end
    if type(def.every) == "table" then
      plainDef.every = { seconds = def.every.seconds, minutes = def.every.minutes }
      if type(def.every.run) == "function" then
        local run = def.every.run
        onObject("rlx:objTick:" .. RES .. ":" .. tostring(name), function(list)
          for _, snap in ipairs(type(list) == "table" and list or {}) do
            local ok, err = pcall(run, objectOf(snap))
            if not ok then lsmp.warn("[RLX] " .. RES .. ": object " .. tostring(name) .. " every: " .. tostring(err)) end
          end
        end)
      end
    end
    spawnHandlers[tostring(name)] = type(def.onSpawn) == "function" and def.onSpawn or nil
    if spawnHandlers[tostring(name)] then
      onObject("rlx:objectSpawned", function(snap)
        local f = type(snap) == "table" and spawnHandlers[tostring(snap.type)]
        if f then f(objectOf(snap)) end
      end)
    end
    if type(def.onRemove) == "function" then
      local f = def.onRemove
      onObject("rlx:objRemove:" .. RES .. ":" .. tostring(name), function(snap) f(snap) end)
    end
    return request("defineObject", name, plainDef)
  end

  -- Live objects from RLX (see objectOf above).
  function RLX.GetObject(id) return objectOf(request("getObject", id)) end
  function RLX.GetObjectFromEntity(netId) return objectOf(request("getObjectFromEntity", netId)) end
  function RLX.GetObjects(filter)
    local out = {}
    for i, snap in ipairs(request("getObjects", filter) or {}) do out[i] = objectOf(snap) end
    return out
  end

  -- Server callback: on the client,
  -- RLX.TriggerServerCallback(name, function(result) end, ...).
  function RLX.RegisterServerCallback(name, fn)
    return lsmp.onCall(name, function(source, ...) return fn(source, ...) end)
  end

  -------------------------------------------------------------------------
  -- Server: database (also works in the sandbox)
  -------------------------------------------------------------------------

  RLX.DB = {}

  -- Every row (SELECT) or { affectedRows, insertId }; nil, error.
  function RLX.DB.query(sql, params)
    local res, err
    if channel then
      res, err = lsmp.call({ name = "rlx:ch:" .. channel, timeoutMs = 30000 }, "sql", sql, params or {})
    else
      local proof = "rlx:p:" .. hex(16)
      local off = lsmp.onCall(proof, function() end)
      res, err = lsmp.call({ name = "rlx:db", timeoutMs = 30000 }, sql, params or {}, RES, proof)
      if type(off) == "function" then pcall(off) end
    end
    if not res then return nil, err end
    if not res.ok then return nil, res.err end
    return res.result
  end

  -- The first row, or nil.
  function RLX.DB.single(sql, params)
    local rows, err = RLX.DB.query(sql, params)
    if not rows then return nil, err end
    return rows[1]
  end

  -- The first value of the first row, or nil.
  function RLX.DB.scalar(sql, params)
    local row, err = RLX.DB.single(sql, params)
    if not row then return nil, err end
    local _, v = next(row)
    if v == lsmp.null then v = nil end
    return v
  end

  -- INSERT: the created id.
  function RLX.DB.insert(sql, params)
    local res, err = RLX.DB.query(sql, params)
    if not res then return nil, err end
    return res.insertId
  end

  -- UPDATE / DELETE: the number of affected rows.
  function RLX.DB.update(sql, params)
    local res, err = RLX.DB.query(sql, params)
    if not res then return nil, err end
    return res.affectedRows
  end

  -------------------------------------------------------------------------
  -- Server: commands
  -------------------------------------------------------------------------

  local function toInt(v)
    v = tonumber(v)
    return v and math.tointeger(v) or nil
  end

  -- A framework text in the server's language (rlx/shared/locales.lua).
  local function Tr(key, ...)
    local s = request("translate", key, ...)
    return type(s) == "string" and s or key
  end
  -- A parameter's name in the server's language ("param_<name>"), or the name itself.
  local function paramLabel(name)
    local s = Tr("param_" .. tostring(name))
    if s == "param_" .. tostring(name) then return tostring(name) end
    return s
  end

  local function usage(params)
    local parts = {}
    for _, p in ipairs(params or {}) do
      local label = paramLabel(p.name)
      parts[#parts + 1] = p.optional and ("[" .. label .. "]") or ("<" .. label .. ">")
    end
    return table.concat(parts, " ")
  end

  local function reply(source, text, kind)
    if source then
      request("notify", source, tostring(text), kind or "info")
      lsmp.emitClient(source, "rlx:chatSystem", tostring(text))
    else
      lsmp.log(tostring(text))
    end
  end

  -- RLX.RegisterCommand("pay", {
  --   help = "Pay someone", permission = false,
  --   params = { { name = "player", type = "player" }, { name = "amount", type = "int" } },
  -- }, function(ctx, args) ... ctx.reply("Paid!") end)
  -- Types : player, playerId, number, int, string, text, item, job, gang, account.
  -- permission: false (everyone), a name, or nil ("command.<name>").
  -- ctx = { source, player (xPlayer or nil), raw, reply(text, kind) }.
  function RLX.RegisterCommand(name, opts, handler)
    opts = opts or {}
    local display = {}
    for _, p in ipairs(opts.params or {}) do
      display[#display + 1] = { name = p.name, help = p.help, type = (p.type == "number" or p.type == "int") and "number" or "string", optional = p.optional == true }
    end
    local permission = opts.permission
    if permission then lsmp.perms.declare(permission, opts.help) end
    local off = lsmp.registerCommand(name, { help = opts.help, params = display, permission = permission }, function(argv, raw, source)
      lsmp.createThread(function()
        if source == nil and opts.console == false then return reply(nil, Tr("cmd_need_player")) end
        local args = {}
        for i, p in ipairs(opts.params or {}) do
          local word = argv[i]
          if p.type == "text" then
            local rest = raw or ""
            for _ = 1, i - 1 do rest = rest:gsub("^%s*%S+", "", 1) end
            word = rest:gsub("^%s+", ""):gsub("%s+$", "")
            if word == "" then word = nil end
          end
          local v, bad
          if word == nil then
            if not p.optional then bad = Tr("cmd_missing", paramLabel(p.name)) end
          elseif p.type == "player" or p.type == "playerId" then
            v = (word == "me" and source) or toInt(word)
            if not v or not lsmp.playerExists(v) then bad = Tr("cmd_bad_player", word)
            elseif p.type == "player" and not RLX.IsPlayerLoaded(v) then bad = Tr("cmd_not_loaded") end
          elseif p.type == "number" then
            v = tonumber(word)
            if not v then bad = Tr("cmd_bad_number", paramLabel(p.name), word) end
          elseif p.type == "int" then
            v = toInt(word)
            if not v then bad = Tr("cmd_bad_number", paramLabel(p.name), word) end
          elseif p.type == "item" or p.type == "job" or p.type == "gang" then
            local exists = (p.type == "item" and RLX.GetItem(word)) or (p.type == "job" and RLX.GetJob(word)) or (p.type == "gang" and RLX.GetGang(word))
            if not exists then bad = Tr("cmd_bad_" .. p.type, word) else v = word end
          elseif p.type == "account" then
            local found = false
            for _, a in ipairs(RLX.GetAccounts()) do if a.name == word then found = true end end
            if not found then bad = Tr("cmd_bad_account", word) else v = word end
          else
            v = word
          end
          if bad then
            reply(source, bad .. "  " .. Tr("cmd_usage", name, usage(opts.params)), "error")
            return
          end
          args[p.name] = v
        end
        local ctx = {
          source = source,
          player = source and RLX.GetPlayer(source) or nil,
          raw = raw,
          reply = function(text, kind) reply(source, text, kind) end,
        }
        local ok, err = pcall(handler, ctx, args)
        if not ok then
          lsmp.warn("[" .. RES .. "] command " .. name .. ": " .. tostring(err))
          reply(source, Tr("cmd_error", tostring(err)), "error")
        end
      end)
    end)
    request("registerCommand", name, { help = opts.help, usage = usage(opts.params), permission = type(permission) == "string" and permission or nil })
    return off
  end

  -------------------------------------------------------------------------
  -- Server: client events, checked
  -------------------------------------------------------------------------

  -- Like RegisterNetEvent + AddEventHandler, with the checks you always forget:
  --   RLX.RegisterNetEvent("myshop:buy", { rate = 5, job = "police", onDuty = true }, function(source, item) end)
  -- opts: rate (calls per second per player, default 10; the rest is dropped and
  -- logged), loaded (default true: a character must be in game), permission,
  -- job / gang (a name or a list), onDuty, minGrade. Returns a function that
  -- stops listening.
  local function listHas(v, name)
    if type(v) == "table" then for _, x in ipairs(v) do if x == name then return true end end return false end
    return v == name
  end
  -- Listens to a client event with checks (rate, loaded, permission, job, gang, onDuty, minGrade).
  function RLX.RegisterNetEvent(name, opts, fn)
    if type(opts) == "function" then fn, opts = opts, {} end
    opts = opts or {}
    local rate = tonumber(opts.rate) or 10
    local hits = {}
    lsmp.on("playerLeave", function(src) hits[src] = nil end)
    return lsmp.onClient(name, function(source, ...)
      local now = lsmp.nowMs()
      local h = hits[source]
      if not h or now - h.t >= 1000 then h = { t = now, n = 0 }; hits[source] = h end
      h.n = h.n + 1
      if h.n > rate then
        if h.n == math.floor(rate) + 1 then
          lsmp.warn("[" .. RES .. "] event " .. name .. ": player #" .. tostring(source) .. " sends too fast, dropped")
          request("log", "security", "Net event flood", RES .. " / " .. name .. " / #" .. tostring(source), "warning")
        end
        return
      end
      local args = table.pack(...)
      lsmp.createThread(function()
        if opts.loaded ~= false and not RLX.IsPlayerLoaded(source) then return end
        if opts.permission and not lsmp.perms.has(source, opts.permission) then return end
        if opts.job or opts.gang then
          local xPlayer = RLX.GetPlayer(source)
          if not xPlayer then return end
          local g = opts.job and xPlayer.job or xPlayer.gang
          if not g or not listHas(opts.job or opts.gang, g.name) then return end
          if opts.onDuty and opts.job and not g.onDuty then return end
          if opts.minGrade and (tonumber(g.grade) or 0) < opts.minGrade then return end
        end
        local ok, err = pcall(fn, source, table.unpack(args, 1, args.n))
        if not ok then lsmp.warn("[" .. RES .. "] event " .. name .. ": " .. tostring(err)) end
      end)
    end)
  end

  -- To one player, a list, or everyone (-1): RLX.TriggerClientEvent("myres:open", source, data).
  function RLX.TriggerClientEvent(name, target, ...)
    if target == -1 or target == nil then return lsmp.emitAllClients(name, ...) end
    return lsmp.emitClient(target, name, ...)
  end

  -- States written by the server only (see "States" above).
  function RLX.SetGlobalState(key, value) return lsmp.setGlobalMeta(key, value) end
  -- Every key starting with prefix becomes server-only on players and entities.
  function RLX.ProtectState(prefix) return request("protectState", prefix) end

  -------------------------------------------------------------------------
  -- Server: instances (a private copy of the world, LS:MP dimensions)
  -------------------------------------------------------------------------

  -- opts = { name, population (false: no traffic nor pedestrians), temporary
  -- (deleted once empty), dimension (a fixed one) }. Returns the instance id.
  function RLX.CreateInstance(opts) return request("createInstance", opts) end
  function RLX.DeleteInstance(id) return request("deleteInstance", id) end
  function RLX.GetInstance(id) return request("getInstance", id) end
  function RLX.GetInstances() return request("getInstances") or {} end
  -- withVehicle (default true): the vehicle they drive goes with them.
  function RLX.SetPlayerInstance(source, id, withVehicle) return request("setPlayerInstance", source, id, withVehicle) end
  function RLX.LeaveInstance(source, withVehicle) return request("leaveInstance", source, withVehicle) end
  function RLX.GetPlayerInstance(source) return request("getPlayerInstance", source) end
  function RLX.GetInstancePlayers(id) return request("getInstancePlayers", id) or {} end

  -- The player falls: RLX.RagdollPlayer(source, 4000, { direction = { x, y, z } }).
  function RLX.RagdollPlayer(source, ms, opts) return request("ragdollPlayer", source, ms, opts) end

  -------------------------------------------------------------------------
  -- Server: decals every player sees (LS:MP 0.6.10+)
  -------------------------------------------------------------------------

  -- An image projected onto a wall, the ground, a vehicle or an object:
  --   RLX.AddDecal({ image = "img/poster.png", position = { x, y, z }, direction = { x = 0, y = 1, z = 0 },
  --                  width = 2, height = 3, depth = 0.5, rotation = 0, opacity = 1, longRange = false })
  --   RLX.AddDecal({ image = "img/logo.png", entity = netId, position = { x = -0.95, y = 0, z = 0.3 },
  --                  direction = { x = 1, y = 0, z = 0 }, width = 1.2, height = 0.6, depth = 0.6 })
  -- image: a file of THIS resource (server side), or data =
  -- the bytes of an image. dimension: one instance only. Returns the id.
  local autoDecal = 0
  function RLX.AddDecal(def)
    if type(def) ~= "table" then return nil, "decal definition expected" end
    if def.id == nil then autoDecal = autoDecal + 1; def.id = RES .. "_decal" .. autoDecal end
    if def.data == nil and def.imageKey == nil and type(def.image) == "string" then
      local ok, data = pcall(lsmp.readResourceFile, def.image, { binary = true })
      def.data = ok and data or nil
    end
    return request("addDecal", def)
  end
  -- Only the options given change: RLX.UpdateDecal(id, { opacity = 0.5, visible = false }).
  function RLX.UpdateDecal(id, changes) return request("updateDecal", id, changes) end
  function RLX.RemoveDecal(id) return request("removeDecal", id) end
  function RLX.GetDecal(id) return request("getDecal", id) end
  function RLX.GetDecals(resource) return request("getDecals", resource) or {} end

  -------------------------------------------------------------------------
  -- Server: props (objects placed for every player, frozen and kept)
  -------------------------------------------------------------------------

  -- local id, netId = RLX.AddProp({ model = "prop_barrier_work05", coords = { x, y, z }, heading = 90,
  --   rotation = { x, y, z }, frozen = true, noOffset = false, dimension = 0, data = {...} })
  -- The spot RLX.PlaceObject returns on the client can be given as is.
  local autoProp = 0
  function RLX.AddProp(def)
    if type(def) ~= "table" then return nil, "prop definition expected" end
    if def.id == nil then autoProp = autoProp + 1; def.id = RES .. "_prop" .. autoProp end
    return request("addProp", def)
  end
  -- Only the options given change: RLX.UpdateProp(id, { coords = c, heading = 180 }).
  function RLX.UpdateProp(id, changes) return request("updateProp", id, changes) end
  function RLX.RemoveProp(id) return request("removeProp", id) end
  function RLX.GetProp(id) return request("getProp", id) end
  function RLX.GetProps(resource) return request("getProps", resource) or {} end
  function RLX.GetPropsInRadius(coords, radius, dimension) return request("getPropsInRadius", coords, radius, dimension) or {} end
  function RLX.GetPropFromEntity(netId) return request("getPropFromEntity", netId) end

  -- The vehicle a player is in: netId, seat (0 = driver); nil on foot.
  function RLX.GetPlayerVehicle(source) return request("getPlayerVehicle", source) end
else
  -------------------------------------------------------------------------
  -- Client
  -------------------------------------------------------------------------

  -- { charId, citizenid, firstname, lastname, accounts, job, gang, inventory, metadata... }
  function RLX.GetPlayerData() return request("getPlayerData") end
  -- IsPlayerLoaded and IsDead are read at every frame by many scripts: the
  -- answer is kept here, updated by the core's local events, and asked
  -- again at most twice a second (not 60 calls to rlx a second).
  local stateCache = {}
  local function cachedFlag(key, fn)
    local c, now = stateCache[key], lsmp.getTickCount()
    if c and now - c.at < 500 then return c.v end
    local v = request(fn) == true
    stateCache[key] = { v = v, at = now }
    return v
  end
  local function setFlag(key, v) stateCache[key] = { v = v, at = lsmp.getTickCount() } end
  lsmp.on("rlx:playerLoaded", function() setFlag("loaded", true); stateCache.dead = nil end)
  lsmp.on("rlx:playerLogout", function() setFlag("loaded", false); setFlag("dead", false) end)
  lsmp.on("rlx:dead", function() setFlag("dead", true) end)
  lsmp.on("rlx:alive", function() setFlag("dead", false) end)
  lsmp.on("resourceStart", function(name) if name == "rlx" then stateCache = {} end end)
  function RLX.IsPlayerLoaded() return cachedFlag("loaded", "isLoaded") end
  function RLX.GetShared() return request("getShared") end
  function RLX.GetAccountMoney(name) return request("getAccountMoney", name) or 0 end
  function RLX.GetItemCount(name) return request("getItemCount", name) or 0 end
  -- Does the local player carry this item (and this many)?
  function RLX.HasItem(name, count) return RLX.GetItemCount(name) >= (count or 1) end
  function RLX.IsDead() return cachedFlag("dead", "isDead") end
  function RLX.ShowNotification(text, kind, durationMs) return request("notify", text, kind, durationMs) end
  RLX.Notify = RLX.ShowNotification
  function RLX.OpenInventory() return request("openInventory") end
  function RLX.CloseInventory() return request("closeInventory") end
  function RLX.Teleport(x, y, z, heading, findGround) return request("teleport", x, y, z, heading, findGround) end

  -- Client-side command: works in the chat ("/name") and in the F8 console
  -- ("name"), without going through the server. fn(args, raw).
  --   RLX.RegisterCommand("openmenu", { help = "Open my menu" }, function(args, raw) ... end)
  function RLX.RegisterCommand(name, opts, fn)
    if type(opts) == "function" then fn, opts = opts, {} end
    opts = opts or {}
    name = tostring(name):lower()
    local function run(args, raw)
      local ok, err = pcall(fn, args or {}, raw or "")
      if not ok then lsmp.warn("[" .. RES .. "] command " .. name .. ": " .. tostring(err)) end
    end
    local ok = pcall(lsmp.registerCommand, name, { help = opts.help }, function(args, raw)
      lsmp.createThread(run, args, raw)
    end)
    if not ok then lsmp.warn("[" .. RES .. "] F8 command refused: " .. name) end
    lsmp.on("rlx:clientCommand:" .. name, function(args, raw) run(args, raw) end)
    return request("registerClientCommand", name, { help = opts.help, usage = opts.usage })
  end

  -- The chat (or your own chat): runs a "/command ..." line if it is
  -- a client command; returns false otherwise (then send it to the server).
  function RLX.RunCommand(line) return request("runCommand", line) == true end

  -- Character screen (rlx_identity or yours): these three functions
  -- wait for the server, call them from a thread.
  function RLX.GetSession() return request("getSession") end
  function RLX.SelectCharacter(id) return request("selectCharacter", id) end
  function RLX.CreateCharacter(input) return request("createCharacter", input) end
  function RLX.DeleteCharacter(id) return request("deleteCharacter", id) end

  -- RLX.TriggerServerCallback(name, function(result) end, ...).
  function RLX.TriggerServerCallback(name, cb, ...)
    local args = table.pack(...)
    lsmp.createThread(function()
      local res, err = lsmp.callServer(name, table.unpack(args, 1, args.n))
      if cb then cb(res, err) end
    end)
  end

  -- Direct version (in a thread): local res = RLX.Callback("shop:buy", "bread")
  function RLX.Callback(name, ...) return lsmp.callServer(name, ...) end

  -- Interaction point of this resource (this player only):
  -- fn(action) with action "press" (or "enter" / "exit" if def.events).
  local autoPoint = 0
  function RLX.AddPoint(def, fn)
    def = def or {}
    if def.id == nil then autoPoint = autoPoint + 1; def.id = "p" .. autoPoint end
    if fn then
      lsmp.on("rlx:point:" .. RES .. ":" .. tostring(def.id), function(action) fn(action) end)
    end
    return request("addPoint", def)
  end

  -- Screens in the world (server: RLX.AddScreen): rlx says which ones are
  -- near; this resource opens its own pages (3D browser) and projects them
  -- (decal). Nothing to call: it works by itself.
  local screens = {}
  local function screenArgs(packed)
    if type(packed) ~= "table" then return {}, 0 end
    local out, n = {}, math.tointeger(packed.n) or 0
    for i = 1, n do local v = packed["a" .. i]; if v == lsmp.null then v = nil end; out[i] = v end
    return out, n
  end
  local function closeScreen(id)
    local s = screens[id]
    if not s then return end
    screens[id] = nil
    if s.decal then pcall(function() s.decal:destroy() end) end
    if s.browser then pcall(function() s.browser:destroy() end) end
  end
  lsmp.on("rlx:screenShow:" .. RES, function(def)
    if type(def) ~= "table" or screens[def.id] then return end
    local okF, create = pcall(function() return lsmp.createBrowser3D end)
    local okD, decal = pcall(function() return lsmp.createDecal end)
    if not okF or type(create) ~= "function" or not okD or type(decal) ~= "function" then return end
    local url = def.url or ("rsc://" .. RES .. "/" .. def.page)
    local ok, b = pcall(create, url, { width = def.w, height = def.h, fps = def.fps })
    if not ok or not b then
      lsmp.warn("[RLX] screen " .. tostring(def.id) .. ": " .. tostring(ok and lsmp.getLastError() or b))
      return
    end
    local s = { browser = b, def = def }
    screens[def.id] = s
    b:on("load", function()
      if screens[def.id] ~= s then return end
      local tex = b:getTexture()
      if not tex then return end
      local opts = { texture = tex, position = def.position, direction = def.direction, width = def.width, height = def.height,
        depth = def.depth, rotation = def.rotation, longRange = def.longRange, opacity = def.opacity }
      if def.entity then
        local okE, ent = pcall(lsmp.getEntityFromNetId, def.entity)
        if not okE or not ent or ent == 0 then return end
        opts.entity = ent
      end
      local okC, d = pcall(decal, opts)
      s.decal = okC and d or nil
      -- What the page missed while it was closed.
      for name, packed in pairs(def.state or {}) do
        local args, n = screenArgs(packed)
        pcall(function() b:emit(name, table.unpack(args, 1, n)) end)
      end
    end)
  end)
  lsmp.on("rlx:screenHide:" .. RES, function(id) closeScreen(id) end)
  lsmp.on("rlx:screenEmit:" .. RES, function(id, name, packed)
    local s = screens[id]
    if not s then return end
    local args, n = screenArgs(packed)
    pcall(function() s.browser:emit(name, table.unpack(args, 1, n)) end)
  end)
  lsmp.emit("rlx:screenReady", RES)

  -- To the server (checked there with RLX.RegisterNetEvent).
  function RLX.TriggerServerEvent(name, ...) return lsmp.emitServer(name, ...) end

  -- The player falls; checked, the server takes over if the game refuses.
  -- RLX.Ragdoll(4000, { velocity = { x, y, z }, direction = { x, y, z }, type = 0 })
  function RLX.Ragdoll(ms, opts) return request("ragdoll", ms, opts) end
  function RLX.IsRagdoll() return request("isRagdoll") == true end

  -- The instance (dimension) the player is in: 0 = the normal world.
  -- RLX.On("instanceChanged", function(id, from) end)
  function RLX.GetCurrentInstance() return request("getCurrentInstance") or 0 end

  -------------------------------------------------------------------------
  -- Client: keys (the RLX actions, and yours: RLX.RegisterKeyAction; players change them in the game settings)
  -------------------------------------------------------------------------

  -- RLX.OnKey("handsup", function() ... end, function() ... end): press and
  -- release of an action, whatever key the player chose. On a recent LS:MP
  -- client it is a real key mapping: nothing fires while the player types in
  -- the chat or a page. Returns a function that stops listening.
  -- RLX.IsKeyDown("radio"): held right now (read here, no call to rlx).
  local keyDown = {}
  lsmp.on("rlx:key", function(name, down) keyDown[name] = down == true or nil end)
  function RLX.OnKey(name, onPress, onRelease)
    return lsmp.on("rlx:key", function(n, down)
      if n ~= name then return end
      local fn
      if down then fn = onPress else fn = onRelease end
      if not fn then return end
      local ok, err = pcall(fn)
      if not ok then lsmp.warn("[" .. RES .. "] key " .. tostring(name) .. ": " .. tostring(err)) end
    end)
  end
  function RLX.IsKeyDown(name) return keyDown[name] == true end

  -------------------------------------------------------------------------
  -- Client: aim, placement, outlines
  -------------------------------------------------------------------------

  -- What the camera looks at: { hit, position, normal, entity, type, netId, model, distance }.
  function RLX.RaycastCamera(maxDistance, opts) return request("raycastCamera", maxDistance, opts) or { hit = false } end
  -- The entity aimed at (game handle) and { type, netId, model, position, distance }:
  -- RLX.GetAimedEntity(8.0, { types = { "vehicle", "object" } }).
  -- Never call getEntityModel on a handle from a raycast: on some entities it
  -- crashes the game. Use info.model (it can be nil for a frame) or
  -- RLX.GetEntityModelSafe(entity).
  function RLX.GetAimedEntity(maxDistance, opts) return request("getAimedEntity", maxDistance, opts) end
  function RLX.GetEntityModelSafe(entity) return request("getEntityModelSafe", entity) end
  -- The middle of an entity's model in the world (a door's center, not its
  -- hinge). model: give it when you know it.
  function RLX.GetEntityCenter(entity, model) return request("getEntityCenter", entity, model) end
  -- Placement mode (a ghost follows the aim; wheel: turn, PgUp / PgDn: height,
  -- E: place, Backspace: cancel). Waits for the player (call it from a thread).
  -- Returns { model, coords, heading, rotation, noOffset } for RLX.AddProp, or nil.
  function RLX.PlaceObject(model, opts) return request("placeObject", model, opts) end
  function RLX.IsPlacing() return request("isPlacing") == true end

  -- An outline around an entity (game handle), drawn by THIS resource and
  -- gone when it stops: RLX.Highlight(entity, { color = "#3d8bff", width = 3, mode = "outline" | "fill" | "dashed" }).
  -- LS:MP draws 32 at most for all resources: take them down when done.
  function RLX.Highlight(entity, opts)
    if type(opts) == "string" then opts = { color = opts } end
    local ok, r = pcall(function() return lsmp.outline.showEntity(entity, opts or { color = "#ffffff", width = 3 }) end)
    return ok and r == true
  end
  -- Removes the outline of an entity.
  function RLX.Unhighlight(entity)
    local ok, r = pcall(function() return lsmp.outline.hideEntity(entity) end)
    return ok and r == true
  end
  -- Removes every outline drawn by this resource.
  function RLX.ClearHighlights()
    local ok, n = pcall(function() return lsmp.outline.clear() end)
    return ok and n or 0
  end

  -- RLX.KeepPage(page, url, { cinema = true }): a page of this resource kept up.
  -- When its process crashes again and again, LS:MP leaves it down: it is
  -- loaded again here (its "load" handler sends its state again). With
  -- cinema (default), it hides while a film plays (RLX.PlayCamera with
  -- hideHud, RLX.SetCinemaMode(true)). Returns the page.
  local keptPages, cinemaOn = {}, false
  function RLX.KeepPage(page, url, opts)
    if not page then return page end
    local entry = { page = page, url = url, cinema = not (type(opts) == "table" and opts.cinema == false), loadedAt = 0 }
    keptPages[#keptPages + 1] = entry
    page:on("load", function() entry.loadedAt = lsmp.getTickCount() end)
    page:on("crash", function(reason)
      local at = lsmp.getTickCount()
      lsmp.warn(("[RLX] %s: its page crashed (%s)"):format(RES, tostring(reason)))
      lsmp.createThread(function()
        lsmp.wait(4000)
        if page:isValid() and entry.loadedAt < at and type(url) == "string" then
          lsmp.warn(("[RLX] %s: page still down, loaded again"):format(RES))
          pcall(function() page:setUrl(url) end)
        end
      end)
    end)
    if cinemaOn and entry.cinema then pcall(function() page:setVisible(false) end) end
    return page
  end
  lsmp.on("rlx:cinema", function(on)
    cinemaOn = on == true
    for _, e in ipairs(keptPages) do
      if e.cinema and e.page:isValid() then pcall(function() e.page:setVisible(not cinemaOn) end) end
    end
  end)
end

-- Any function this copy does not know yet (added in a
-- newer version of rlx) is asked directly from the framework:
-- RLX.GetPlayerCount() calls "getPlayerCount" in rlx. So an old
-- copy of this file is enough for new features.
setmetatable(RLX, {
  __index = function(t, key)
    if type(key) ~= "string" or key == "" then return nil end
    local name = key:sub(1, 1):lower() .. key:sub(2)
    local fn = function(...) return request(name, ...) end
    rawset(t, key, fn)
    return fn
  end,
})
