-- RLX (client): the weapon in hand, in items mode (server/weapons.lua).
-- The server says which weapon is in hand ("rlx:weaponEquip"); the character
-- holds only that one.
-- - A gun: the game gets its magazine AND the spare rounds (the ammo items of
--   the inventory) as its reserve. GTA's own counter shows "12 / 38", GTA
--   reloads by itself (R, or the trigger on an empty magazine). What is left in
--   the gun (total and magazine) is reported: the server takes the rounds used
--   from the ammo items.
-- - A throwable holds as many throws as there are items; each throw is reported.
-- - Melee and tools: no count.
-- Keys 1-5 (key actions hotbar1..hotbar5) use the items of slots 1-5.

if lsmp.gameType() ~= "MP" then return end

local function itemsMode() return Modules.on("weapons") and Config.Weapons and Config.Weapons.mode == "items" end

-- Game natives by name, looked up once (missing in a build: nil).
local natCache = {}
local function lookup(name)
  local f = natCache[name]
  if f == nil then
    local okF, g = pcall(function() return _ENV[name] end)
    f = okF and type(g) == "function" and g or false
    natCache[name] = f
  end
  return f
end
local function nat(name, ...)
  local f = lookup(name)
  if not f then return nil end
  local ok, r = pcall(f, ...)
  if ok then return r end
end
-- The rounds in the magazine (getAmmoInClip gives a boolean, then the count).
local function clipOf(ped, hash)
  local f = lookup("getAmmoInClip")
  if not f then return nil end
  local ok, a, b = pcall(f, ped, hash)
  if not ok then return nil end
  if type(b) == "number" then return math.tointeger(b) or math.floor(b) end
  if type(a) == "number" then return math.tointeger(a) or math.floor(a) end
  return nil
end

local UNARMED = nil
-- held = { weapon, hash, serial, kind, clip (size), components, tint,
--   ammo (magazine as the server knows it), spare (ammo items), synced (the
--   game's total matching the server), sentTotal, sentClip, sent, uses }
local held = nil
-- Death, back to life, a new ped: for a moment the game reports wrong ammo.
local quietUntil = 0
local function quiet(ms) quietUntil = math.max(quietUntil, lsmp.getTickCount() + ms) end

local function counted(h) return h.kind == "gun" or h.kind == "throwable" end

-- The spare rounds of a gun: its ammo items in the inventory.
local function spareRounds(h)
  local def = h and WeaponList and WeaponList[(h.weapon or ""):lower()]
  local ammo = def and def.ammo
  if not ammo or h.kind ~= "gun" then return 0 end
  local n = 0
  for _, it in ipairs((Client.data and Client.data.inventory) or {}) do
    if it.name == ammo then n = n + (Util.toInt(it.count) or 0) end
  end
  return n
end

local function give()
  local h = held
  if not h then return end
  local ped = playerPedId()
  nat("removeAllPedWeapons", ped, true)
  local total = 0
  if h.kind == "gun" then
    h.spare = spareRounds(h)
    total = math.max(0, h.ammo) + h.spare
  elseif h.kind == "throwable" then total = math.max(0, h.ammo)
  elseif h.kind == "tool" then total = 9999 end
  nat("giveWeaponToPed", ped, h.hash, total, false, true)
  for _, c in ipairs(h.components or {}) do nat("giveWeaponComponentToPed", ped, h.hash, nat("getHashKey", c)) end
  if (h.tint or 0) > 0 then nat("setPedWeaponTintIndex", ped, h.hash, h.tint) end
  if counted(h) then nat("setPedAmmo", ped, h.hash, total) end
  h.synced, h.sentTotal, h.sentClip = total, total, h.ammo
  nat("setCurrentPedWeapon", ped, h.hash, true)
  if h.kind == "gun" then
    -- The magazine as it was left (put away with 7: back with 7). The game
    -- fills it when the weapon is created in hand: set again for a moment.
    nat("setAmmoInClip", ped, h.hash, math.max(0, h.ammo))
    h.settleUntil = lsmp.getTickCount() + 1500
    local mine = h
    lsmp.createThread(function()
      while held == mine and lsmp.getTickCount() < (mine.settleUntil or 0) do
        lsmp.wait(0)
        local p = playerPedId()
        local clip = clipOf(p, mine.hash)
        -- Only a magazine the game filled (more than left in it): shots stay shots.
        if clip and clip > math.max(0, mine.ammo) then nat("setAmmoInClip", p, mine.hash, math.max(0, mine.ammo)) end
      end
    end)
  end
end

-- The weapon in hand for a HUD (local event "rlx:weaponState"): its label,
-- the rounds in the magazine and the spare rounds (ammo items) in the
-- inventory; false when nothing counted is in hand.
local lastState, currentState = nil, false
local function pushState()
  local h = held
  local state = false
  if h and counted(h) then
    local def = WeaponList and WeaponList[(h.weapon or ""):lower()]
    local label = def and def.label
    if type(label) == "table" then label = label[Config.Locale or "en"] or label.en end
    state = { weapon = h.weapon, label = label or h.weapon, kind = h.kind, ammo = math.max(0, h.ammo), clip = h.clip, spare = h.kind == "gun" and (h.spare or 0) or nil }
  end
  local key = state and (state.weapon .. ":" .. state.ammo .. ":" .. tostring(state.spare)) or "none"
  if key == lastState then return end
  lastState, currentState = key, state
  lsmp.emit("rlx:weaponState", state)
end
-- RLX.GetWeaponState() (client/api.lua): the same table, for a HUD that starts later.
function Client.getWeaponState() return currentState end

-- What is left in the gun goes to the server: the total (magazine + reserve)
-- and the magazine. The server takes the rounds used from the ammo items.
local function reportGun(h, force)
  local ped = playerPedId()
  local total = nat("getAmmoInPedWeapon", ped, h.hash)
  local clip = clipOf(ped, h.hash)
  if type(total) ~= "number" then return end
  clip = clip or math.min(total, h.ammo)
  if total == h.sentTotal and clip == h.sentClip then return end
  local now = lsmp.getTickCount()
  if not force and now - (h.sent or 0) < 1000 then return end
  -- Only down: the game never gives rounds.
  if total > h.synced then return end
  lsmp.emitServer("rlx:weaponShots", h.serial, total, clip)
  h.sentTotal, h.sentClip, h.sent = total, clip, now
  -- What the server will make of it (it answers only if it differs).
  local size = h.clip > 0 and h.clip or total
  local newClip = math.max(0, math.min(clip, size, total))
  local newSpare = total - newClip
  if newSpare > (h.spare or 0) then newSpare = h.spare or 0; newClip = total - newSpare end
  h.ammo, h.synced = newClip, total
end

local function report(force)
  local h = held
  if not h then return end
  if h.kind == "gun" then
    -- (Not while the magazine is being set back after taking it in hand.)
    if lsmp.getTickCount() >= quietUntil and lsmp.getTickCount() >= (h.settleUntil or 0) then reportGun(h, force) end
    return
  end
  local now = lsmp.getTickCount()
  if not force and now - (h.sent or 0) < 2000 then return end
  if h.kind == "throwable" then
    if h.sentTotal ~= h.ammo then
      lsmp.emitServer("rlx:weaponShots", h.serial, h.ammo)
      h.sentTotal, h.sent = h.ammo, now
    end
  elseif (h.uses or 0) > 0 then
    lsmp.emitServer("rlx:weaponShots", h.serial, h.uses)
    h.uses, h.sent = 0, now
  end
end

-- The server's count changed (ammo bought, given, stored, reloaded from an
-- item...): the game's total follows by the same amount, the rounds fired
-- and not yet reported stay fired.
local function follow(reloaded)
  local h = held
  if not h or h.kind ~= "gun" then return end
  h.spare = spareRounds(h)
  local base = math.max(0, h.ammo) + h.spare
  local ped = playerPedId()
  if base ~= h.synced then
    local total = nat("getAmmoInPedWeapon", ped, h.hash) or h.synced
    local target = math.max(0, total + (base - h.synced))
    nat("setPedAmmo", ped, h.hash, target)
    h.synced, h.sentTotal = base, target
  end
  if reloaded then
    local clip = clipOf(ped, h.hash)
    if clip ~= h.ammo then
      if nat("getSelectedPedWeapon", ped) ~= h.hash then nat("setCurrentPedWeapon", ped, h.hash, true) end
      nat("setAmmoInClip", ped, h.hash, h.ammo)
      nat("makePedReload", ped)
    end
    h.sentClip = h.ammo
  end
end

lsmp.onServer("rlx:weaponEquip", function(w)
  if held then report(true) end
  if type(w) ~= "table" then
    held = nil
    nat("removeAllPedWeapons", playerPedId(), true)
    pushState()
    return
  end
  held = { weapon = w.weapon, hash = nat("getHashKey", w.weapon), serial = w.serial, ammo = Util.toInt(w.ammo) or 0,
    kind = w.kind or "tool", clip = Util.toInt(w.clip) or 0, components = w.components, tint = Util.toInt(w.tint) or 0, uses = 0, spare = 0 }
  give()
  pushState()
end)

-- New count from the server: the magazine (guns) or the throws left.
lsmp.onServer("rlx:weaponAmmo", function(s, ammo, reloaded)
  local h = held
  if not h or h.serial ~= s then return end
  h.ammo = Util.toInt(ammo) or h.ammo
  if h.kind == "gun" then
    follow(reloaded)
  else
    nat("setPedAmmo", playerPedId(), h.hash, h.ammo)
    h.sentTotal = h.ammo
  end
  pushState()
end)

-- Ammo items added or removed: the reserve of the gun in hand follows. The
-- changes of one server action come as several messages: applied together.
local followToken = 0
lsmp.on("rlx:inventoryChanged", function()
  if not held then return end
  followToken = followToken + 1
  local mine = followToken
  lsmp.createThread(function()
    lsmp.wait(150)
    if mine == followToken and held then follow(false); pushState() end
  end)
end)

-- What the inventory decides: no weapon wheel and no weapon switching (on
-- foot or in a vehicle). One protected call per frame for the controls.
local BLOCKED = { 37, 157, 158, 159, 160, 161, 162, 163, 164, 165, 16, 17, 99, 100, 115, 116 }
local function disableAll(f) for i = 1, #BLOCKED do f(0, BLOCKED[i], true) end end
-- The trigger: on foot (24, 257), driver (69) and passenger (92).
local TRIGGERS = { 24, 257, 69, 92 }
local function triggerHeld()
  for i = 1, #TRIGGERS do
    if nat("isDisabledControlPressed", 0, TRIGGERS[i]) or nat("isControlPressed", 0, TRIGGERS[i]) then return true end
  end
  return false
end

lsmp.onTick(function()
  if not itemsMode() then return end
  if natCache.disableControlAction == nil then nat("disableControlAction", 0, 37, true) end
  local dis = natCache.disableControlAction
  if dis then pcall(disableAll, dis) end
  local h = held
  if not h then return end
  if h.kind == "tool" and nat("isPedShooting", playerPedId()) then
    h.uses = (h.uses or 0) + 1
  elseif h.kind == "gun" then
    -- Nothing left at all: the game never gets the trigger (a single frame
    -- starts its empty-gun loop: raise, click, lower, again). The trigger is
    -- held off on every frame while the gun is empty, without waiting for a
    -- press: the game reports a press of a control that is not held off only
    -- through isControlPressed, so the press is read once it is held off.
    if (nat("getAmmoInPedWeapon", playerPedId(), h.hash) or 0) <= 0 then
      if dis then for i = 1, #TRIGGERS do pcall(dis, 0, TRIGGERS[i], true) end end
      if triggerHeld() then nat("disablePlayerFiring", nat("playerId"), true) end
    end
  end
end)

-- Twice a second: what is left; every second: the right weapon in hand.
lsmp.createThread(function()
  local n = 0
  while true do
    lsmp.wait(500)
    n = n + 1
    if itemsMode() and Client.data and not Client.dead then
      local ped = playerPedId()
      local h = held
      if h then
        if not nat("hasPedGotWeapon", ped, h.hash, false) then
          if h.kind == "throwable" and h.ammo <= 1 and lsmp.getTickCount() >= quietUntil then
            -- The last one was thrown: the game took the weapon away.
            h.ammo = 0
            report(true)
          elseif n % 2 == 0 then
            quiet(2000)
            give() -- a new ped (respawn, skin), or the game took it
          end
        else
          if h.kind == "throwable" and lsmp.getTickCount() >= quietUntil then
            local a = nat("getAmmoInPedWeapon", ped, h.hash)
            if a and a < h.ammo then h.ammo = a end
          end
          report(false)
        end
        pushState()
      end
      -- No weapon other than the one in hand (picked up, given by a script).
      -- On foot only: in a vehicle the game reports its own selection.
      if n % 2 == 0 then
        UNARMED = UNARMED or nat("getHashKey", "WEAPON_UNARMED")
        local cur = nat("getSelectedPedWeapon", ped)
        if cur and cur ~= UNARMED and (not h or cur ~= h.hash) and not nat("isPedInAnyVehicle", ped, false)
          and nat("hasPedGotWeapon", ped, cur, false) then
          nat("removeAllPedWeapons", ped, true)
          if h then give() end
        end
      end
    end
  end
end)

-- The weapon stays in hand until the player puts it away (using its item
-- again): the game must not swap it for the fists when it is empty. GTA
-- reloads by itself from the reserve (the ammo items).
local function keepSettings()
  nat("setWeaponsNoAutoswap", true)
  nat("setWeaponsNoAutoreload", false)
end
lsmp.createThread(function()
  keepSettings()
  while true do
    lsmp.wait(250)
    local h = held
    if h and itemsMode() and Client.data and not Client.dead and h.kind ~= "throwable" then
      local ped = playerPedId()
      local inVeh = nat("isPedInAnyVehicle", ped, false)
      -- Shooting from a vehicle (passenger, or a driver allowed by the config).
      if inVeh then nat("setPlayerCanDoDriveBy", nat("playerId"), true) end
      UNARMED = UNARMED or nat("getHashKey", "WEAPON_UNARMED")
      -- Put back in hand if the game put it away on its own (empty).
      -- (On foot: in a vehicle the game shows only the weapons it can use there.)
      if not inVeh and lsmp.getTickCount() >= quietUntil and nat("getSelectedPedWeapon", ped) == UNARMED and nat("hasPedGotWeapon", ped, h.hash, false)
        and not nat("isPedSwimming", ped) and not nat("isPedClimbing", ped) and not nat("isPedRagdoll", ped) and not nat("isPedInParachuteFreeFall", ped) then
        keepSettings()
        nat("setCurrentPedWeapon", ped, h.hash, true)
      end
    end
  end
end)

lsmp.on("playerDeath", function(pid) if pid == Client.me then quiet(600000) end end)
lsmp.on("rlx:alive", function() quietUntil = lsmp.getTickCount() + 3000; if held then lsmp.wait(600); give() end end)
lsmp.on("playerSpawn", function(pid) if pid == Client.me then quiet(3000); if held then lsmp.wait(400); give() end end end)
lsmp.on("rlx:playerLogout", function() held = nil; pushState() end)

-- Keys 1-5: the items of slots 1-5 (a weapon: in hand / put away).
lsmp.on("rlx:key", function(name, down)
  if not down or not itemsMode() or not Config.Weapons.hotbar or not Client.data or Client.dead then return end
  local n = name:match("^hotbar(%d)$")
  if not n then return end
  lsmp.createThread(function() lsmp.callServer("rlx:useHotbar", tonumber(n)) end)
end)
