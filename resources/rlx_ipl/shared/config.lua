-- RLX IPL: settings. Works on its own, with or without RLX.
--
-- Families loaded at start (shared/catalog.lua). Then, in game, admins change
-- everything with /ipl (kept from one restart to the next).

IplConfig = {
  -- Language of the messages and labels: "en", "fr", "es", "pt" or "de" (locales/).
  -- Standalone: set the same language as Config.Locale of rlx.
  locale = "en",
  groups = {
    base = true,          -- GTA V: interiors of the base map (dealership, FIB, morgue...)
    online = true,        -- GTA Online: aircraft carrier, yacht, LS Car Meet...
    executive = true,     -- CEO offices
    bikers = true,        -- clubhouses and labs
    importexport = true,  -- vehicle warehouse
    gunrunning = true,    -- bunker, closed entrances
    smuggler = true,      -- hangar
    doomsday = true,      -- facility hatches
    afterhours = true,    -- nightclub
    casino = true,        -- Diamond Casino, penthouse
    contract = true,      -- agency, Record A studios
  },
  -- Entry by entry, over the families: { north_yankton = true, ufo = false }.
  overrides = {},
  -- LS:MP permission for /ipl (the admin group has everything).
  permission = "rlx_ipl.manage",
}

function IplT(key, ...)
  local set = Locales[IplConfig.locale] or Locales.en
  local s = set[key] or Locales.en[key] or key
  local args = table.pack(...)
  return (s:gsub("{(%d+)}", function(i) local v = args[tonumber(i)]; return v == nil and "" or tostring(v) end))
end

-- A label in several languages ({ en = "...", fr = "..." }) becomes one text: the
-- table's own, else the one of Labels.<code> (locales/), by its English name.
function IplLabel(v)
  if type(v) ~= "table" then return v end
  local lang = IplConfig.locale
  if v[lang] then return v[lang] end
  local dict = type(Labels) == "table" and Labels[lang]
  if type(dict) == "table" and v.en and dict[v.en] then return dict[v.en] end
  return v.en or "?"
end