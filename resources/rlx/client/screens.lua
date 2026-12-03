-- RLX (client): screens in the world (server/screens.lua). This file decides
-- which screens are near; the page itself is opened by the resource that
-- owns it (a 3D page can only show its own resource's pages): lib/rlx.lua
-- receives "rlx:screenShow:<resource>", "rlx:screenHide:<resource>" and
-- "rlx:screenEmit:<resource>".

if lsmp.gameType() ~= "MP" then return end

Screens = { list = {}, shown = {} }

local function myDimension()
  local ok, d = pcall(lsmp.getPlayerDimension, Client.me)
  return ok and d or 0
end

local function hide(id)
  local s = Screens.list[id]
  if not Screens.shown[id] then return end
  Screens.shown[id] = nil
  if s then lsmp.emit("rlx:screenHide:" .. s.owner, id) end
end

local function show(s)
  if Screens.shown[s.id] then return end
  Screens.shown[s.id] = true
  lsmp.emit("rlx:screenShow:" .. s.owner, s)
end

-- Near enough, same instance, its entity streamed in.
local function wanted(s, me, dim)
  if s.dimension and s.dimension ~= dim then return false end
  local pos = s.position
  if s.entity then
    local ok, ent = pcall(lsmp.getEntityFromNetId, s.entity)
    if not ok or not ent or ent == 0 then return false end
    pos = getEntityCoords(ent, true)
  end
  local d2 = (pos.x - me.x) ^ 2 + (pos.y - me.y) ^ 2 + (pos.z - me.z) ^ 2
  -- A little margin before closing, so it does not flicker at the edge.
  local limit = Screens.shown[s.id] and s.distance + 8 or s.distance
  return d2 <= limit * limit
end

function Screens.refresh()
  local me = getEntityCoords(playerPedId(), true)
  local dim = myDimension()
  for id, s in pairs(Screens.list) do
    if wanted(s, me, dim) then show(s) else hide(id) end
  end
end

lsmp.onServer("rlx:screenSet", function(s)
  if type(s) ~= "table" or not s.id then return end
  hide(s.id)
  Screens.list[s.id] = s
  Screens.refresh()
end)

lsmp.onServer("rlx:screenRemove", function(id)
  hide(id)
  Screens.list[id] = nil
end)

lsmp.onServer("rlx:screenEmit", function(id, name, args)
  local s = Screens.list[id]
  if not s then return end
  s.state = s.state or {}
  s.state[name] = args
  if Screens.shown[id] then lsmp.emit("rlx:screenEmit:" .. s.owner, id, name, args) end
end)

-- The owning resource restarted: its pages are opened again.
lsmp.on("rlx:screenReady", function(resource)
  for id, s in pairs(Screens.list) do
    if s.owner == resource and Screens.shown[id] then Screens.shown[id] = nil end
  end
  Screens.refresh()
end)

lsmp.createThread(function()
  lsmp.wait(1500)
  local list = lsmp.callServer("rlx:screens")
  for _, s in ipairs(type(list) == "table" and list or {}) do Screens.list[s.id] = s end
  while true do
    if Client.data then pcall(Screens.refresh) end
    lsmp.wait(500)
  end
end)
