-- RLX (client): GTA's own world, as Config.World says (shared/config.lua).
-- Wanted stars, the services the game sends by itself, random cops, distant
-- sirens, weapons and cash dropped by NPCs, weapons found in vehicles, NPCs
-- attacking on sight, health coming back by itself, the idle camera.
-- Pedestrians and traffic are LS:MP's (server.cfg, Population...).

if lsmp.gameType() ~= "MP" then return end

-- Game natives by name, looked up once (missing in a build: nil).
local natCache = {}
local function nat(name, ...)
  local f = natCache[name]
  if f == nil then
    local okF, g = pcall(function() return _ENV[name] end)
    f = okF and type(g) == "function" and g or false
    natCache[name] = f
  end
  if not f then return nil end
  local ok, r = pcall(f, ...)
  if ok then return r end
end

local function cfg()
  local w = Config.World
  if type(w) ~= "table" or not Modules.on("world") then return nil end
  return w
end

-- The game's dispatch services, by family.
local SERVICES = {
  police = { 1, 2, 4, 6, 7, 8, 9, 10, 12, 13 }, -- cars, helicopters, SWAT, riders, roadblocks, boats
  fire = { 3 }, ambulance = { 5 }, army = { 14 }, gangs = { 11, 15 },
}
-- NPC groups that attack players on sight in GTA.
local HOSTILE_GROUPS = {
  "AMBIENT_GANG_LOST", "AMBIENT_GANG_MEXICAN", "AMBIENT_GANG_FAMILY", "AMBIENT_GANG_BALLAS", "AMBIENT_GANG_MARABUNTE",
  "AMBIENT_GANG_CULT", "AMBIENT_GANG_SALVA", "AMBIENT_GANG_WEICHENG", "AMBIENT_GANG_HILLBILLY", "SECURITY_GUARD", "PRIVATE_SECURITY", "ARMY", "GUARD_DOG",
}

-- Settings the game keeps once set.
local function applyOnce(w)
  local me = nat("playerId")
  if w.wantedLevel == false then nat("setMaxWantedLevel", 0) else nat("setMaxWantedLevel", 5) end
  local d = type(w.dispatch) == "table" and w.dispatch or {}
  for family, ids in pairs(SERVICES) do
    local on = d[family] ~= false
    for _, id in ipairs(ids) do nat("enableDispatchService", id, on) end
  end
  nat("setAmbientPedsDropMoney", w.npcDropMoney ~= false)
  if w.healthRegen ~= nil and me then nat("setPlayerHealthRechargeMultiplier", me, (tonumber(w.healthRegen) or 0) + 0.0) end
  if w.aggressiveNpcs == false then
    local player = nat("getHashKey", "PLAYER")
    for _, g in ipairs(HOSTILE_GROUPS) do
      local h = nat("getHashKey", g)
      if h and player then nat("setRelationshipBetweenGroups", 1, h, player) end -- 1 = respect: no attack unprovoked
    end
  end
end

-- Settings the game resets: every frame, kept light.
lsmp.onTick(function()
  local w = cfg()
  if not w then return end
  if w.vehicleRewards == false then nat("disablePlayerVehicleRewards", nat("playerId")) end
  if w.randomCops == false then
    nat("setCreateRandomCops", false)
    nat("setCreateRandomCopsNotOnScenarios", false)
    nat("setCreateRandomCopsOnScenarios", false)
  end
end)

local lastIdle = 0
lsmp.createThread(function()
  lsmp.wait(1000)
  local w = cfg()
  if w then applyOnce(w) end
  local n = 0
  while true do
    lsmp.wait(1000)
    w = cfg()
    if w then
      n = n + 1
      local me = nat("playerId")
      -- No stars: cleared if a script or the game gave some.
      if w.wantedLevel == false and me and (nat("getPlayerWantedLevel", me) or 0) > 0 then
        nat("clearPlayerWantedLevel", me)
        nat("setPlayerWantedLevel", me, 0, false)
        nat("setPlayerWantedLevelNow", me, false)
      end
      if w.distantSirens == false then nat("distantCopCarSirens", false) end
      -- NPCs around: they keep their weapon when they die.
      if w.npcDropWeapons == false then
        local okP, peds = pcall(function() return lsmp.getGamePool({ types = { "ped" } }) end)
        if okP and type(peds) == "table" then
          for i = 1, #peds do nat("setPedDropsWeaponsWhenDead", peds[i], false) end
        end
      end
      -- The idle camera: pushed back every 20 s.
      if w.idleCamera == false and lsmp.getTickCount() - lastIdle > 20000 then
        lastIdle = lsmp.getTickCount()
        nat("invalidateIdleCam")
        nat("invalidateVehicleIdleCam")
      end
      -- Every 30 s (a new ped after a respawn, a game script): set again.
      if n % 30 == 0 then applyOnce(w) end
    end
  end
end)

lsmp.on("playerSpawn", function(pid) if pid == lsmp.getLocalPlayer() then local w = cfg(); if w then applyOnce(w) end end end)
