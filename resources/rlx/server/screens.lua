-- RLX: screens in the world. A web page of your resource (HTML, video,
-- a live dashboard...) shown on a wall, a sign, the ground or a vehicle, for
-- every player, live: LS:MP renders the page into a texture (3D browser) and
-- projects it like a decal, lit like the world.
--
--   local id = RLX.AddScreen({
--     page = "screens/tv.html",            -- a page of YOUR resource's webui folder
--     position = { x, y, z }, direction = { x = 0, y = 1, z = 0 },  -- into the wall
--     width = 3.2, height = 1.8,           -- meters
--     resolution = { 1280, 720 }, fps = 30, distance = 40,
--   })
--   RLX.EmitScreen(id, "show", "Wanted: John Doe")   -- to the page, on every client
--   RLX.RemoveScreen(id)
--
-- Each client opens the page only near the screen (`distance`), so a screen
-- costs nothing far away. The last value sent for each event name is kept and
-- given again to a page opened later (a player who arrives sees the same).

Screens = { list = {}, auto = 0 }

local function num(v, min, max, default)
  v = Util.toNumber(v)
  if not v then return default end
  return math.max(min, math.min(max, v))
end

function Screens.add(def, owner)
  if type(def) ~= "table" then return nil, "definition expected" end
  local page, url = def.page, def.url
  if page ~= nil and (type(page) ~= "string" or page == "" or page:find("%.%.") or page:find("^/") or #page > 200) then return nil, "invalid page" end
  if url ~= nil and (type(url) ~= "string" or not url:match("^https://") or #url > 500) then return nil, "url must be https://" end
  if not page and not url then return nil, "page or url expected" end
  local pos = Util.vec(def.position or def.coords)
  local entity = Util.toInt(def.entity)
  if not pos then return nil, "position expected" end
  local id = def.id ~= nil and tostring(def.id) or nil
  if not id then Screens.auto = Screens.auto + 1; id = tostring(owner) .. "_screen" .. Screens.auto end
  if not id:match("^[%w_%-%.:]+$") or #id > 64 then return nil, "invalid id" end
  local res = type(def.resolution) == "table" and def.resolution or {}
  local s = {
    id = id, owner = owner, page = page, url = url,
    position = { x = pos.x, y = pos.y, z = pos.z },
    direction = Util.vec(def.direction) or { x = 0.0, y = 0.0, z = -1.0 },
    rotation = Util.toNumber(def.rotation), entity = entity,
    width = num(def.width, 0.05, 50, 2.0), height = num(def.height, 0.05, 50, 1.125), depth = num(def.depth, 0.05, 20, 1.0),
    w = math.floor(num(res[1] or res.width, 16, 2048, 1024)), h = math.floor(num(res[2] or res.height, 16, 2048, 576)),
    fps = math.floor(num(def.fps, 1, 60, 30)), distance = num(def.distance, 5, 300, 40),
    dimension = Util.toInt(def.dimension), longRange = def.longRange == true, opacity = Util.toNumber(def.opacity),
    state = (Screens.list[id] and Screens.list[id].state) or {},
  }
  Screens.list[id] = s
  lsmp.emitAllClients("rlx:screenSet", s)
  return id
end

function Screens.remove(id, owner)
  id = tostring(id)
  local s = Screens.list[id]
  if not s or (owner and s.owner ~= owner and owner ~= "rlx") then return false end
  Screens.list[id] = nil
  lsmp.emitAllClients("rlx:screenRemove", id)
  return true
end

-- An event for the page of a screen, on every client (and kept for later ones).
function Screens.emit(id, owner, name, ...)
  local s = Screens.list[tostring(id)]
  if not s or (owner and s.owner ~= owner and owner ~= "rlx") or type(name) ~= "string" then return false end
  local args = Util.pack(...)
  s.state[name] = args
  lsmp.emitAllClients("rlx:screenEmit", s.id, name, args)
  return true
end

function Screens.all(owner)
  local out = {}
  for id, s in pairs(Screens.list) do
    if not owner or s.owner == owner then out[id] = { id = id, owner = s.owner, page = s.page, url = s.url, position = s.position, width = s.width, height = s.height } end
  end
  return out
end

function Screens.unregisterResource(resource)
  for id, s in pairs(Screens.list) do if s.owner == resource then Screens.remove(id) end end
end

lsmp.onCall("rlx:screens", function(source)
  if source == nil then return nil end
  local out = {}
  for _, s in pairs(Screens.list) do out[#out + 1] = s end
  return out
end)
