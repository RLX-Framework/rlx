-- RLX (client): characters asleep (server/sleepers.lua). Each client that sees
-- one dresses it with the character's appearance (local event
-- "rlx:applySkinTo", served by the skin resource) and shows "Zzz" above it.

if lsmp.gameType() ~= "MP" then return end

local function sleeperOf(netId)
  local ok, id = pcall(lsmp.getEntityMeta, netId, "rlx:ped")
  if not ok or type(id) ~= "string" then return nil end
  return id:match("^sleeper:(.+)$")
end

local function handleOf(netId)
  local ok, h = pcall(lsmp.getEntityFromNetId, netId)
  if not ok or not h or h == 0 then return nil end
  return h
end

local shown = {} -- [netId] = citizenid

local function dress(netId, cid)
  local h
  for _ = 1, 40 do
    h = handleOf(netId)
    if h then break end
    lsmp.wait(50)
  end
  if not h or shown[netId] ~= cid then return end
  local res = lsmp.callServer("rlx:sleeperSkin", cid)
  if type(res) == "table" and type(res.skin) == "table" and handleOf(netId) == h then
    lsmp.emit("rlx:applySkinTo", h, res.skin, res.sex)
  end
  local d = Util.toNumber(Config.Sleepers and Config.Sleepers.labelDistance) or 0
  if d > 0 then
    local c = getEntityCoords(h, true)
    Texts3D["rlx:sleeper:" .. netId] = { owner = "rlx", coords = { x = c.x, y = c.y, z = c.z + 0.6 }, text = L("sleeper_label"),
      distance = d, scale = 0.42, r = 200, g = 210, b = 255, a = 200 }
  end
end

lsmp.on("entityStreamIn", function(netId)
  local cid = sleeperOf(netId)
  if not cid then return end
  shown[netId] = cid
  lsmp.createThread(function() dress(netId, cid) end)
end)

lsmp.on("entityStreamOut", function(netId)
  if not shown[netId] then return end
  shown[netId] = nil
  Texts3D["rlx:sleeper:" .. netId] = nil
end)
