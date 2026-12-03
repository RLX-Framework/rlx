-- RLX (client): NPCs placed by the server (server/peds.lua). Every client makes
-- them invincible, calm and frozen on its side; the client that simulates one
-- (LS:MP owner) plays its animation or scenario, and gives its weapon.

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

local function flagsOf(netId)
  local ok, f = pcall(lsmp.getEntityMeta, netId, "rlx:pedFlags")
  return ok and type(f) == "table" and f or nil
end

local function handleOf(netId)
  local ok, h = pcall(lsmp.getEntityFromNetId, netId)
  if not ok or not h or h == 0 then return nil end
  return h
end

local function isMine(netId)
  local ok, o = pcall(function() return lsmp.getEntityOwner(netId) end)
  return ok and o ~= nil and o == Client.me
end

local animLoaded = {}
local function loadDict(dict)
  if animLoaded[dict] then return true end
  nat("requestAnimDict", dict)
  for _ = 1, 100 do
    if nat("hasAnimDictLoaded", dict) then animLoaded[dict] = true; return true end
    lsmp.wait(10)
  end
  return false
end

-- What the owner does with the ped.
local function play(netId, h, f)
  if f.scenario then
    if not nat("isPedUsingScenario", h, f.scenario) then nat("taskStartScenarioInPlace", h, f.scenario, 0, true) end
  elseif f.anim then
    if not nat("isEntityPlayingAnim", h, f.anim.dict, f.anim.clip, 3) and loadDict(f.anim.dict) then
      nat("taskPlayAnim", h, f.anim.dict, f.anim.clip, 8.0, -8.0, -1, f.anim.flag or 1, 0.0, false, false, false)
    end
  end
  if f.weapon then nat("giveWeaponToPed", h, nat("getHashKey", f.weapon), 250, false, true) end
end

local function apply(netId, f)
  f = f or flagsOf(netId)
  if type(f) ~= "table" then return end
  local h = handleOf(netId)
  if not h then return end
  nat("setEntityInvincible", h, f.invincible == true)
  nat("setPedCanRagdoll", h, f.invincible ~= true)
  nat("freezeEntityPosition", h, f.frozen == true)
  if f.calm then
    nat("setBlockingOfNonTemporaryEvents", h, true)
    nat("setPedFleeAttributes", h, 0, false)
    nat("setPedCombatAttributes", h, 17, true)
  end
  if isMine(netId) then lsmp.createThread(function() play(netId, h, f) end) end
end

local near = {} -- [netId] = true: RLX peds streamed in here
lsmp.on("entityStreamIn", function(netId) if flagsOf(netId) then near[netId] = true; apply(netId) end end)
lsmp.on("entityStreamOut", function(netId) near[netId] = nil end)
lsmp.on("entityAdopt", function(netId) if flagsOf(netId) then apply(netId) end end)
lsmp.on("metaChange", function(_, netId, _, value)
  if type(value) == "table" then apply(netId, value) end
end, { scope = "entity", key = "rlx:pedFlags" })

-- The owner keeps the animation or the scenario going (a shove, a reload).
lsmp.createThread(function()
  while true do
    lsmp.wait(3000)
    for netId in pairs(near) do
      local f = flagsOf(netId)
      if f and (f.anim or f.scenario) and isMine(netId) then
        local h = handleOf(netId)
        if h then play(netId, h, f) end
      end
    end
  end
end)
