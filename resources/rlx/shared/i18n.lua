-- RLX: languages (server and client).
--
-- The server's language is Config.Locale. A language is a locales/<code>.lua
-- file in each resource: Locales.<code> (the texts, by key) and Labels.<code>
-- (the names written in the configs: { en = "Bread", fr = "Pain" } tables,
-- translated by their English text, so a config never has to be edited).
-- Server owners change any text of any resource in rlx/locales/custom.lua
-- (CustomTexts), which updates leave alone.
--
-- Texts: "{1}" is the first value; "{1|item|items}" picks the singular or the
-- plural form after the number given as value 1 (rules of each language).

I18n = {}

-- The languages RLX knows, with their own name.
I18n.names = {
  en = "English", fr = "Français", es = "Español", pt = "Português (Brasil)", de = "Deutsch",
}

-- Thousands and decimal separators.
local SEP = {
  en = { ",", "." }, fr = { " ", "," }, es = { ".", "," }, pt = { ".", "," }, de = { ".", "," },
}

-- Singular for these numbers ("one"), plural otherwise.
local ONE = {
  fr = function(n) return math.abs(n) < 2 end,
  pt = function(n) return math.abs(n) < 2 end,
}
local function isOne(n, lang) local f = ONE[lang]; if f then return f(n) end return n == 1 end

function I18n.lang() return Config.Locale or "en" end

-- The languages this framework has texts for: { { code, name }, ... } (English first).
function I18n.available()
  local out = {}
  for code in pairs(Locales or {}) do
    if type(code) == "string" and code:match("^%l%l$") then out[#out + 1] = { code = code, name = I18n.names[code] or code } end
  end
  table.sort(out, function(a, b)
    if a.code == "en" then return true elseif b.code == "en" then return false end
    return a.code < b.code
  end)
  return out
end

-- "{1}" -> value 1; "{1|one|other}" -> the form for the number given as value 1.
function I18n.format(text, args, lang)
  if type(text) ~= "string" then return tostring(text) end
  args = args or {}
  lang = lang or I18n.lang()
  text = text:gsub("{(%d+)|([^|{}]*)|([^|{}]*)}", function(i, one, other)
    local n = tonumber(args[tonumber(i)]) or 0
    return isOne(n, lang) and one or other
  end)
  return (text:gsub("{(%d+)}", function(i)
    local v = args[tonumber(i)]
    if v == nil then return "" end
    return tostring(v)
  end))
end

-- 1234567.5 -> "1,234,567.5" (en), "1 234 567,5" (fr), "1.234.567,5" (es, pt, de).
function I18n.number(n, decimals, lang)
  n = tonumber(n)
  if not n then return "" end
  local sep = SEP[lang or I18n.lang()] or SEP.en
  local neg = n < 0
  n = math.abs(n)
  local s
  if decimals and decimals > 0 then s = ("%." .. decimals .. "f"):format(n)
  elseif math.tointeger(n) then s = tostring(math.tointeger(n))
  else s = ("%.2f"):format(n):gsub("0+$", ""):gsub("%.$", "") end
  local int, frac = s:match("^(%d+)%.?(%d*)$")
  int = int or s
  int = int:reverse():gsub("(%d%d%d)", "%1|"):reverse()
  int = int:gsub("^|", ""):gsub("|", function() return sep[1] end)
  return (neg and "-" or "") .. int .. ((frac and frac ~= "") and (sep[2] .. frac) or "")
end

-- Texts a server owner changed (rlx/locales/custom.lua) for a resource and a language.
function I18n.custom(res, lang)
  local c = type(CustomTexts) == "table" and CustomTexts[res]
  return type(c) == "table" and type(c[lang]) == "table" and c[lang] or nil
end

-- A name of a config ({ en = "Bread", ... }) in a language: the server owner's
-- own name first, then the table, then the language's labels, then English.
I18n.seen = {} -- every name met (rlx locales: which ones a language misses)
function I18n.label(v, lang, labels)
  if type(v) ~= "table" or type(v.en) ~= "string" then return v end
  I18n.seen[v.en] = v
  lang = lang or I18n.lang()
  local custom = type(CustomTexts) == "table" and type(CustomTexts.labels) == "table" and CustomTexts.labels[lang]
  if type(custom) == "table" and type(custom[v.en]) == "string" then return custom[v.en] end
  if type(v[lang]) == "string" then return v[lang] end
  local dict = labels or Labels
  dict = type(dict) == "table" and dict[lang]
  if type(dict) == "table" and type(dict[v.en]) == "string" then return dict[v.en] end
  return v.en
end

-- Every key of a set of texts compared with English: what a language misses,
-- what it has in more, and the texts whose values ({1}, {2}...) differ.
function I18n.compare(set, lang)
  local en, other = type(set) == "table" and set.en or {}, type(set) == "table" and set[lang] or {}
  local missing, extra, values = {}, {}, {}
  local function marks(s)
    local m = {}
    for i in tostring(s):gmatch("{(%d+)") do m[i] = true end
    local out = {}
    for i in pairs(m) do out[#out + 1] = i end
    table.sort(out)
    return table.concat(out, ",")
  end
  for k, v in pairs(en) do
    if other[k] == nil then missing[#missing + 1] = k
    elseif marks(v) ~= marks(other[k]) then values[#values + 1] = k end
  end
  for k in pairs(other) do if en[k] == nil then extra[#extra + 1] = k end end
  table.sort(missing); table.sort(extra); table.sort(values)
  return { missing = missing, extra = extra, values = values, total = (function() local n = 0 for _ in pairs(en) do n = n + 1 end return n end)() }
end
