-- RLX Dispatch (client): the alert card on screen, the animated blips
-- (flashing icon, pulsing circle), the sound, GPS, "last call" key.

if lsmp.gameType() ~= "MP" then return end

local T = RLX.Translator(Locales)
local C = DispatchConfig

-- Game natives by name, looked up once (missing in a build: false).
local nativeLookup = {}
local function native(name, ...)
  local ok, f = true, nativeLookup[name]
  if f == nil then
    local okL, g = pcall(function() return _ENV[name] end)
    f = okL and type(g) == "function" and g or false
    nativeLookup[name] = f
  end
  if ok and type(f) == "function" then return pcall(f, ...) end
  return false
end

local PAGE_URL = "rsc://rlx_dispatch/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 44 }), PAGE_URL)
page:on("load", function()
  page:emit("init", { texts = Locales[RLX.GetLocale() or "en"] or Locales.en, card = C.card, colors = C.colors })
end)
page:on("log", function(text) lsmp.log("[rlx_dispatch page] " .. tostring(text)) end)

local shown = {} -- [id] = true: blips of the calls in progress

local function street(c)
  local ok, s1, s2 = native("getStreetNameAtCoord", c.x + 0.0, c.y + 0.0, (c.z or 0.0) + 0.0)
  if not ok or not s1 then return nil end
  local okA, a = native("getStreetNameFromHashKey", s1)
  local okB, b = native("getStreetNameFromHashKey", s2)
  a = okA and a ~= "" and a or nil
  b = okB and b ~= "" and b or nil
  if a and b then return a .. " / " .. b end
  return a
end

local function distanceTo(c)
  local p = getEntityCoords(playerPedId(), true)
  return math.sqrt((p.x - c.x) ^ 2 + (p.y - c.y) ^ 2)
end

local function addBlips(a, fresh)
  if shown[a.id] then return end
  shown[a.id] = true
  local b = C.blip or {}
  local life = math.max(1, a.left or C.duration) * 1000
  RLX.AddBlip({ id = "call_" .. a.id .. "_area", coords = a.coords, radius = a.radius or b.pulseRadius or 45.0, color = a.color or b.color,
    alpha = a.radius and 110 or 140, pulse = fresh and (b.flashSeconds or 12) * 1000 or nil, duration = life })
  RLX.AddBlip({ id = "call_" .. a.id, coords = a.coords, sprite = a.sprite or b.sprite or 1, color = a.color or b.color, scale = b.scale or 1.0,
    label = ("#%d %s"):format(a.id, a.title or ""), shortRange = false, flash = fresh and (b.flashSeconds or 12) * 1000 or nil,
    priority = 12, duration = life })
end

local function removeBlips(id)
  if not shown[id] then return end
  shown[id] = nil
  RLX.RemoveBlip("call_" .. id)
  RLX.RemoveBlip("call_" .. id .. "_area")
end

lsmp.onServer("rlx_dispatch:new", function(a)
  if type(a) ~= "table" or type(a.coords) ~= "table" then return end
  addBlips(a, true)
  local s = C.sound
  if s then native("playSoundFrontend", -1, s.name, s.set, true) end
  local job = RLX.GetJob()
  page:emit("alert", {
    id = a.id, code = a.code, title = a.title, text = a.text, icon = a.icon,
    street = street(a.coords), distance = distanceTo(a.coords), job = job and job.name,
    key = RLX.GetKeyLabel("dispatchLast") or "J",
  })
end)

lsmp.onServer("rlx_dispatch:sync", function(list)
  local keep = {}
  for _, a in ipairs(type(list) == "table" and list or {}) do
    keep[a.id] = true
    addBlips(a, false)
  end
  for id in pairs(shown) do if not keep[id] then removeBlips(id) end end
end)

lsmp.onServer("rlx_dispatch:closed", function(id)
  removeBlips(id)
  page:emit("closed", id)
end)

lsmp.onServer("rlx_dispatch:taken", function(id, by)
  page:emit("taken", id, by)
end)

lsmp.on("rlx:playerLogout", function()
  for id in pairs(shown) do removeBlips(id) end
  page:emit("clear")
end)

-- The key: "Last call: GPS" (J by default, Esc > Settings > Key Bindings).
-- Only the jobs that receive calls get this key (DispatchConfig.jobs).
RLX.RegisterKeyAction("dispatchLast", T("key_last"), "J", { en = "Jobs", fr = "Métiers" }, { job = DispatchConfig.jobs })
RLX.OnKey("dispatchLast", function()
  if not RLX.IsPlayerLoaded() or RLX.IsDead() then return end
  local job = RLX.GetJob()
  if not job or not job.onDuty then return end
  lsmp.emitServer("rlx_dispatch:last")
end)

lsmp.onServer("rlx_dispatch:gps", function(c)
  if type(c) ~= "table" or not c.x then return end
  native("setNewWaypoint", c.x + 0.0, c.y + 0.0)
end)
