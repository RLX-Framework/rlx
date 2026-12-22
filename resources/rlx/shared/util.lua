-- RLX: small tools shared by the server and the client.

IS_SERVER = lsmp.onClient ~= nil

Util = {}

-- The version of RLX (server/main.lua: Core.version, lib/rlx.lua: RLX.LIB_VERSION).
Util.VERSION = "0.33.0"

-- Translated text: L("paycheck", 120) -> "Paycheck received: 120 $."
-- The server owner's text (locales/custom.lua) first, then the language, then
-- English. "{1|item|items}": singular or plural after the number (shared/i18n.lua).
local function text(key, lang)
  local custom = I18n.custom("rlx", lang)
  if custom and custom[key] ~= nil then return custom[key] end
  local set = Locales[lang]
  if set and set[key] ~= nil then return set[key] end
  custom = I18n.custom("rlx", "en")
  if custom and custom[key] ~= nil then return custom[key] end
  return Locales.en[key]
end

-- True if a translation exists for this key.
function Lhas(key) return text(key, I18n.lang()) ~= nil end

function L(key, ...)
  local lang = I18n.lang()
  return I18n.format(text(key, lang) or key, table.pack(...), lang)
end

-- Errors: every failure has a stable code (RLX.GetLastError in the lib).
-- E("not_enough_money") returns the translated message, like L(), and
-- remembers its code. The bridge sends the code with the result.
Errors = { last = nil, lastText = nil }

function E(code, ...)
  local text = L(code, ...)
  Errors.last, Errors.lastText = code, text
  return text
end

function Errors.reset() Errors.last, Errors.lastText = nil, nil end

-- The code of an error message a function returned: the one E() gave it, or
-- one made from an English developer message ("invalid coords" ->
-- "invalid_coords", "unknown company: bar" -> "unknown_company").
function Errors.codeOf(msg)
  if msg == nil then return nil end
  msg = tostring(msg)
  if Errors.last and Errors.lastText == msg then return Errors.last end
  if msg:match("^module_disabled:") then return "module_disabled" end
  local head = msg:match("^([^:%(]+)") or msg
  head = head:lower():gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", "")
  if head == "" then return "error" end
  return head:sub(1, 48)
end

function Util.trim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- An integer, or nil: accepts 12, 12.0, "12"; refuses 1.5, "abc", NaN.
function Util.toInt(v)
  if type(v) == "string" then v = tonumber(v) end
  if type(v) ~= "number" or v ~= v then return nil end
  return math.tointeger(v)
end

-- true if version a is older than b. Versions are texts ("0.14.0"); a
-- number is an old lib/rlx.lua version (1 to 12), older than any text.
local function versionParts(v)
  if type(v) == "number" then return { -1, v } end
  local out = {}
  for n in tostring(v or ""):gmatch("%d+") do out[#out + 1] = tonumber(n) end
  return out
end
function Util.versionOlder(a, b)
  local x, y = versionParts(a), versionParts(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p < q end
  end
  return false
end

-- A finite number, or nil.
function Util.toNumber(v)
  if type(v) == "string" then v = tonumber(v) end
  if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
  return v
end

-- An LS:MP function, or nil if this server does not have it (older version).
-- Util.api("clock", "set") for lsmp.clock.set.
function Util.api(a, b)
  local ok, v = pcall(function() local x = lsmp[a]; if b then x = type(x) == "table" and x[b] or nil end; return x end)
  if ok and type(v) == "function" then return v end
  return nil
end

function Util.clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

function Util.deepCopy(v)
  if type(v) ~= "table" or v == lsmp.null then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = Util.deepCopy(x) end
  return out
end

-- A copy that LS:MP can send to another resource: it refuses tables with
-- holes ({ [3] = ..., [11] = ... }), so their number keys become texts ("11").
function Util.wireSafe(v)
  if type(v) ~= "table" or v == lsmp.null then return v end
  local n, count, list = #v, 0, true
  for k in pairs(v) do
    count = count + 1
    if math.type(k) ~= "integer" or k < 1 or k > n then list = false end
  end
  list = list and count == n
  local out = {}
  for k, x in pairs(v) do out[(list or type(k) ~= "number") and k or tostring(k)] = Util.wireSafe(x) end
  return out
end

-- Two simple values (numbers, texts, tables of texts) identical?
function Util.equals(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  for k, v in pairs(a) do if not Util.equals(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

function Util.isEmpty(t)
  return t == nil or next(t) == nil
end

-- 12345678 -> "12,345,678" (en), "12 345 678" (fr), "12.345.678" (es, pt, de).
function Util.formatMoney(n) return I18n.number(n) end

-- Arguments of a call between resources, packed in a table with text
-- keys (the only safe shape when there are nils in the middle).
function Util.pack(...)
  local t = { n = select("#", ...) }
  for i = 1, t.n do
    local v = select(i, ...)
    if v ~= nil then t["a" .. i] = v end
  end
  return t
end

function Util.unpack(t)
  if type(t) ~= "table" then return end
  local n = Util.toInt(t.n) or 0
  local out = {}
  for i = 1, n do
    local v = t["a" .. i]
    if v == lsmp.null then v = nil end
    out[i] = v
  end
  return table.unpack(out, 1, n)
end

-- An item, job or account name: lower case, digits, _ and -.
function Util.isName(s)
  return type(s) == "string" and #s >= 1 and #s <= 64 and s:match("^[%w_%-]+$") ~= nil
end

-- A position: a table {x, y, z}, or an engine Vector3. Beware:
-- under LS:MP, type(v) of a Vector3 is "vector3" (neither "table" nor "userdata").
function Util.isVec(v)
  local t = type(v)
  if t ~= "table" and t ~= "vector3" and t ~= "userdata" then return false end
  local ok, x, y = pcall(function() return v.x, v.y end)
  return ok and type(x) == "number" and type(y) == "number"
end

-- A field of a value that may be a Vector3 (reading "heading" on a
-- Vector3 may raise an error): nil if it does not exist.
function Util.field(v, key)
  if type(v) == "table" then return v[key] end
  local ok, r = pcall(function() return v[key] end)
  return ok and r or nil
end

-- A copy as a plain table { x, y, z } (floats), or nil.
function Util.vec(v)
  if not Util.isVec(v) then return nil end
  -- Finite numbers only: LS:MP refuses NaN and infinities in a position.
  local x, y = Util.toNumber(v.x), Util.toNumber(v.y)
  if not x or not y then return nil end
  local z = Util.toNumber(v.z) or 0.0
  return { x = x + 0.0, y = y + 0.0, z = z + 0.0 }
end

-- Distance between two positions {x,y,z} (Vector3 or table).
function Util.distance(a, b)
  if not a or not b then return math.huge end
  local dx, dy, dz = a.x - b.x, a.y - b.y, (a.z or 0) - (b.z or 0)
  return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Proximity queries (lsmp.getClosestEntity, lsmp.getEntitiesInRadius).
-- The docs accept a table position, but servers 0.6.7 and 0.6.8
-- refuse a table ("number expected, got table"): they want a
-- Vector3 or three numbers (checked on the real server). As a last
-- resort (server), we walk the entities ourselves.
local spatialForm = {}

local function spatialCall(name, pos, radius, opts)
  local f = lsmp[name]
  if type(f) ~= "function" then return false end
  local x, y, z = pos.x + 0.0, pos.y + 0.0, (Util.toNumber(pos.z) or 0) + 0.0
  -- Three numbers first (accepted by 0.6.7 and 0.6.8, whatever the type
  -- of the position), then the position as given. The form that worked is
  -- tried first, the others stay as backups.
  local forms = spatialForm[name] == "pos" and { "pos", "xyz" } or { "xyz", "pos" }
  for _, form in ipairs(forms) do
    local ok, r
    if form == "pos" then
      if radius then ok, r = pcall(f, pos, radius, opts) else ok, r = pcall(f, pos, opts) end
    else
      if radius then ok, r = pcall(f, x, y, z, radius, opts) else ok, r = pcall(f, x, y, z, opts) end
    end
    if ok then spatialForm[name] = form; return true, r end
  end
  spatialForm[name] = nil
  return false
end

local function hasType(types, t)
  if not types then return true end
  for _, v in ipairs(types) do if v == t then return true end end
  return false
end

-- Manual scan (server only: lsmp.getEntities).
local function scan(pos, radius, opts)
  if type(lsmp.getEntities) ~= "function" then return {} end
  local ok, ids = pcall(lsmp.getEntities, { types = opts.types, dimension = opts.dimension or 0 })
  if not ok or type(ids) ~= "table" then return {} end
  local out = {}
  for _, netId in ipairs(ids) do
    local c = lsmp.getEntityCoords(netId)
    local d = c and Util.distance(c, pos)
    if d and (radius <= 0 or d <= radius) and hasType(opts.types, lsmp.getEntityType and lsmp.getEntityType(netId) or nil) then
      out[#out + 1] = { netId = netId, d = d }
    end
  end
  table.sort(out, function(a, b) return a.d < b.d end)
  return out
end

-- The form that worked ("pos", "xyz" or nil = manual scan), for the log.
function Util.spatialForm(name) return spatialForm[name or "getClosestEntity"] end

-- opts = { types = { "vehicle" }, maxRadius = 5.0, dimension = 0 }: a netId or nil.
function Util.closestEntity(pos, opts)
  if not Util.isVec(pos) then return nil end
  opts = opts or {}
  local ok, r = spatialCall("getClosestEntity", pos, nil, opts)
  if ok then return r end
  local found = scan(pos, opts.maxRadius or 0, opts)
  return found[1] and found[1].netId or nil
end

-- opts = { types, dimension }: the list of netIds within `radius` meters.
function Util.entitiesInRadius(pos, radius, opts)
  if not Util.isVec(pos) then return {} end
  opts = opts or {}
  local ok, r = spatialCall("getEntitiesInRadius", pos, radius, opts)
  if ok then
    local out = {}
    for _, id in ipairs(r or {}) do out[#out + 1] = id end
    return out
  end
  local out = {}
  for i, e in ipairs(scan(pos, radius, opts)) do out[i] = e.netId end
  return out
end

---------------------------------------------------------------------------
-- Translations of data labels: a label is a string, or one text per
-- language: { en = "Bread", fr = "Pain" } (must include "en").
---------------------------------------------------------------------------

function Util.isLocalized(v)
  if type(v) ~= "table" or type(v.en) ~= "string" then return false end
  for k, x in pairs(v) do
    if type(k) ~= "string" or not k:match("^%l%l$") or type(x) ~= "string" then return false end
  end
  return true
end

-- The text for the server's language (Config.Locale): the server owner's
-- name, the table's own, the language's labels (Labels.<code>), else English.
function Util.tr(v, lang)
  if not Util.isLocalized(v) then return v end
  return I18n.label(v, lang)
end

-- Every { en, fr... } label of a table, in place.
function Util.localizeTree(t, lang, depth)
  depth = depth or 0
  if type(t) ~= "table" or depth > 12 then return t end
  for k, v in pairs(t) do
    if Util.isLocalized(v) then t[k] = Util.tr(v, lang)
    elseif type(v) == "table" then Util.localizeTree(v, lang, depth + 1) end
  end
  return t
end

-- The framework's own data (Config, items, jobs, gangs) in the server's language.
for _, data in ipairs({ Config, Items or {}, Jobs or {}, Gangs or {} }) do Util.localizeTree(data) end
