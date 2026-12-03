-- RLX Emotes (client): emotes, walk styles, hands up, crouch, ragdoll.

if lsmp.gameType() ~= "MP" then return end

-- Under LS:MP, getVehiclePedIsIn(ped, false) also returns the last vehicle, even on foot.
local function vehicleOf(ped) if not isPedInAnyVehicle(ped, false) then return 0 end return getVehiclePedIsIn(ped, false) end


local T = RLX.Translator(Locales)

local byName = {}
for _, c in ipairs(Emotes) do for _, e in ipairs(c.list) do byName[e.name] = e end end
local walkByName = {}
for _, w in ipairs(WalkStyles) do walkByName[w.name] = w end

local playing = nil   -- the running emote
local handsUp, crouched = false, false
local walk = nil      -- current walk style set (or nil)

local function ped() return playerPedId() end

local function loadDict(dict)
  requestAnimDict(dict)
  local t = 0
  while not hasAnimDictLoaded(dict) and t < 3000 do lsmp.wait(10); t = t + 10 end
  return hasAnimDictLoaded(dict)
end

local function loadSet(set)
  requestAnimSet(set)
  local t = 0
  while not hasAnimSetLoaded(set) and t < 3000 do lsmp.wait(10); t = t + 10 end
  return hasAnimSetLoaded(set)
end

local function stop()
  if not playing and not handsUp then return end
  playing, handsUp = nil, false
  clearPedTasks(ped())
end

local function play(e)
  local p = ped()
  if vehicleOf(p) ~= 0 then return RLX.ShowNotification(T("in_vehicle"), "error") end
  stop()
  if e.scenario then
    taskStartScenarioInPlace(p, e.scenario, 0, true)
  elseif e.dict and loadDict(e.dict) then
    taskPlayAnim(p, e.dict, e.clip, 8.0, -8.0, -1, e.flag or 49, 0.0, false, false, false)
  else
    return
  end
  playing = e
end

local function applyWalk()
  local p = ped()
  if crouched then return end
  if walk and loadSet(walk) then setPedMovementClipset(p, walk, 0.25)
  else resetPedMovementClipset(p, 0.25) end
end

-- Menu: categories, then emotes.
local function menu()
  while true do
    local items = { { label = T("stop"), value = "stop" } }
    for i, c in ipairs(Emotes) do items[#items + 1] = { label = c.cat, value = i, rightLabel = tostring(#c.list) } end
    local v = RLX.OpenMenu({ title = T("title"), items = items })
    if not v then return end
    if v == "stop" then return stop() end
    local cat = Emotes[v]
    local list = {}
    for i, e in ipairs(cat.list) do list[i] = { label = e.label, rightLabel = "/e " .. e.name, value = i } end
    local i = RLX.OpenMenu({ title = cat.cat, subtitle = T("title"), items = list })
    if i then return play(cat.list[i]) end
  end
end

RLX.RegisterCommand("emotes", { help = T("emotes_help") }, function() menu() end)
RLX.RegisterCommand("e", { help = T("e_help"), usage = T("e_usage") }, function(args)
  local name = args and args[1] and tostring(args[1]):lower()
  if not name then return menu() end
  if name == "c" or name == "stop" then return stop() end
  local e = byName[name]
  if not e then return RLX.ShowNotification(T("unknown", name), "error") end
  play(e)
end)

-- Walk style: kept with the character (server).
local function setWalk(w)
  walk = w and w.set or nil
  applyWalk()
  lsmp.createThread(function() lsmp.callServer("rlx_emotes:walk", w and w.name or nil) end)
end

local function walkCommand(args)
  local name = args and args[1] and tostring(args[1]):lower()
  if name and walkByName[name] then return setWalk(walkByName[name]) end
  local items = {}
  for i, w in ipairs(WalkStyles) do items[i] = { label = w.label, rightLabel = w.name, value = i } end
  local i = RLX.OpenMenu({ title = T("walk_title"), items = items })
  if i then setWalk(WalkStyles[i]) end
end
-- /walk [name].
RLX.RegisterCommand("walk", { help = T("walk_help"), usage = T("walk_usage") }, walkCommand)

lsmp.on("rlx:playerLoaded", function()
  local saved = RLX.GetMeta("walk")
  local w = type(saved) == "string" and (walkByName[saved] or walkByName[(LegacyWalkNames or {})[saved] or ""])
  walk = w and w.set or nil
  lsmp.wait(2000)
  applyWalk()
end)
lsmp.on("rlx:applySkin", function() lsmp.wait(1500); applyWalk() end)

-- Fall down / get up (G or /ragdoll): the first press falls, the second gets
-- up. While down, only the ragdoll's timer is renewed each frame: renewing
-- the fall itself restarts its animation (a jolt of the body, footsteps).
-- Up anyway (the game ended it): down again. Death or a vehicle ends it.
local function keepDown(p)
  local isDown = false
  pcall(function() isDown = isPedRagdoll(p) == true end)
  if isDown and pcall(function() resetPedRagdollTimer(p) end) then return end
  pcall(function() setPedToRagdoll(p, 1000, 1000, 0, false, false, false) end)
end

local down = false
local function toggleRagdoll()
  if down then down = false; return end
  down = true
  lsmp.createThread(function()
    stop()
    RLX.Ragdoll(1500) -- checked: the server takes over if the game refuses
    local checked = 0
    while down do
      local p = ped()
      if vehicleOf(p) ~= 0 then break end
      checked = checked + 1
      if checked >= 30 then checked = 0; if RLX.IsDead() then break end end
      keepDown(p)
      lsmp.wait(0)
    end
    down = false
  end)
end

RLX.RegisterCommand("ragdoll", { help = T("ragdoll_help") }, toggleRagdoll)

-- Keys: actions "handsup" (X: hands up, or stop the emote), "crouch" (Ctrl),
-- "ragdoll" (G: fall down, again: get up).
-- On foot, alive, loaded.
local function canAct()
  return RLX.IsPlayerLoaded() and not RLX.IsDead() and vehicleOf(ped()) == 0
end

RLX.OnKey("ragdoll", function()
  if (canAct() or down) and not RLX.IsPlacing() then toggleRagdoll() end
end)

RLX.OnKey("handsup", function()
  if not canAct() then return end
  if playing or handsUp then return stop() end
  lsmp.createThread(function()
    if loadDict("missminuteman_1ig_2") then
      taskPlayAnim(ped(), "missminuteman_1ig_2", "handsup_base", 8.0, -8.0, -1, 49, 0.0, false, false, false)
      handsUp = true
    end
  end)
end)

RLX.OnKey("crouch", function()
  if not canAct() then return end
  crouched = not crouched
  lsmp.createThread(function()
    if crouched and loadSet("move_ped_crouched") then
      setPedMovementClipset(ped(), "move_ped_crouched", 0.25)
    else
      crouched = false
      applyWalk()
    end
  end)
end)

-- The game's own action on the crouch key (stealth mode on Ctrl) stays off.
local crouchControl = EmotesConfig.crouchKey
local function refreshControl() crouchControl = RLX.GetKey("crouch") end
lsmp.on("rlx:keysChanged", refreshControl)
lsmp.createThread(refreshControl)
lsmp.onTick(function()
  if crouchControl then disableControlAction(0, crouchControl, true) end
end)
