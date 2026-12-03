-- RLX (client): the character's weapons (loadout module).
-- Weapons come from the metadata ("loadout"); they are given back to the
-- character on spawn and on every change. The ammo fired
-- is reported to the server regularly.

if lsmp.gameType() ~= "MP" then return end

Weapons = { given = {}, reported = {} }

-- Weapons as items (Config.Weapons.mode = "items"): client/weapons.lua.
local function loadoutMode() return Modules.on("weapons") and not (Config.Weapons and Config.Weapons.mode == "items") end

local function loadoutOf()
  local d = Client.data
  local l = d and d.metadata and d.metadata.loadout
  return type(l) == "table" and l or {}
end

function Weapons.apply()
  if not loadoutMode() or not Client.data then return end
  local ped = playerPedId()
  local want = {}
  for _, w in ipairs(loadoutOf()) do
    local hash = getHashKey(w.name)
    want[hash] = true
    if hasPedGotWeapon(ped, hash, false) then
      setPedAmmo(ped, hash, w.ammo)
    else
      giveWeaponToPed(ped, hash, w.ammo, false, false)
    end
    Weapons.reported[w.name] = w.ammo
  end
  -- Weapons given before and removed since.
  for hash in pairs(Weapons.given) do
    if not want[hash] then removeWeaponFromPed(ped, hash) end
  end
  Weapons.given = want
end

-- While the game replaces or recreates the character (spawn, new
-- appearance model, back to life), it reports for a few moments missing
-- weapons and 0 ammo. Nothing is reported during those moments, and
-- the saved loadout is put back afterwards.
Weapons.quietUntil = 0
local function quiet(ms) Weapons.quietUntil = math.max(Weapons.quietUntil, lsmp.getTickCount() + ms) end

lsmp.on("rlx:playerLoaded", function() quiet(8000); lsmp.wait(500); Weapons.apply() end)
lsmp.on("rlx:setMeta", function(key) if key == "loadout" then Weapons.apply() end end)
lsmp.on("playerSpawn", function(pid)
  if pid ~= Client.me then return end
  quiet(5000)
  lsmp.wait(300)
  Weapons.apply()
end)
lsmp.on("rlx:dead", function() quiet(600000) end)
lsmp.on("rlx:alive", function()
  Weapons.quietUntil = lsmp.getTickCount() + 5000
  lsmp.wait(500)
  Weapons.apply()
end)
lsmp.on("playerDeath", function(pid) if pid == Client.me then quiet(600000) end end)

-- Ammo fired: sent only when it changed, and only
-- for the weapons the character really holds. A missing weapon
-- (character recreated, new model) is given back instead of being counted as 0.
local lastPed = nil
function Weapons.report()
  if not (loadoutMode() and Client.data and not Client.dead) then return end
  local ped = playerPedId()
  if ped ~= lastPed then
    -- New character in the game: give the weapons back, count nothing.
    local first = lastPed == nil
    lastPed = ped
    if not first then quiet(3000); Weapons.apply(); return end
  end
  if lsmp.getTickCount() < Weapons.quietUntil then return end
  local report, any, missing = {}, false, false
  for _, w in ipairs(loadoutOf()) do
    local hash = getHashKey(w.name)
    if not hasPedGotWeapon(ped, hash, false) then
      missing = true
    else
      local ammo = getAmmoInPedWeapon(ped, hash)
      if ammo and ammo ~= Weapons.reported[w.name] then
        report[w.name] = ammo
        Weapons.reported[w.name] = ammo
        w.ammo = math.min(w.ammo, ammo)
        any = true
      end
    end
  end
  if missing then Weapons.apply() end
  if any then lsmp.emitServer("rlx:ammo", report) end
end

lsmp.createThread(function()
  while true do
    lsmp.wait(math.max(3, Config.Loadout.ammoReportSeconds) * 1000)
    Weapons.report()
  end
end)

lsmp.on("rlx:playerLogout", function() Weapons.given = {} end)
