-- RLX Doorlock (client): applies the state of the doors around the player
-- (the game's door system, or the door frozen if it is missing), the lock's
-- click, and /doorcreate (aim at a door, fill in the form).

if lsmp.gameType() ~= "MP" then return end

local T = RLX.Translator(Locales)
local doors = {}      -- [id] = door (from the server)
local applied = {}    -- [doorHash] = last state given to the game
local labels = {}     -- [id] = { center, locked }: "Locked" / "Open" at the middle of the door

local function nat(name, ...)
  local args = table.pack(...)
  local ok, r = pcall(function() return _ENV[name](table.unpack(args, 1, args.n)) end)
  if ok then return true, r end
  return false
end

local function modelHash(m)
  if type(m) == "number" then return m end
  local ok, h = nat("getHashKey", m)
  return ok and h or lsmp.hash(m)
end

local function leafHash(id, i) return lsmp.hash("rlx_door:" .. id .. ":" .. i) end
local function isLocked(id) return lsmp.getGlobalMeta("rlx_doorlock:" .. id) == true end

-- Locked while still open: the leaf swings closed first (a locked door stays
-- where it is), then it locks. Each frame the swing starts again from where
-- the leaf really is (someone may push it meanwhile), and the door locks only
-- once it has stayed closed a few frames. After CLOSE_TIMEOUT it is put
-- closed and locked anyway. Unlocked meanwhile: the closing stops.
local closing = {}   -- [doorHash] = token
local CLOSE_SPEED = 1.6      -- open ratio per second (1 = wide open)
local CLOSE_TIMEOUT = 8000   -- ms
local CLOSED_FRAMES = 6

local function ratioOf(h)
  local ok, r = nat("doorSystemGetOpenRatio", h)
  return ok and type(r) == "number" and r or nil
end

local function lockClosed(h)
  nat("doorSystemSetOpenRatio", h, 0.0, false, true)
  nat("doorSystemSetDoorState", h, 1, false, true)
end

local function closeThenLock(h)
  local ratio = ratioOf(h)
  if not ratio or math.abs(ratio) < 0.02 then return lockClosed(h) end
  local token = {}
  closing[h] = token
  lsmp.createThread(function()
    nat("doorSystemSetDoorState", h, 0, false, true)
    local started, still, r = lsmp.nowMs(), 0, ratio
    while closing[h] == token and still < CLOSED_FRAMES and lsmp.nowMs() - started < CLOSE_TIMEOUT do
      r = ratioOf(h) or r
      if math.abs(r) <= 0.02 then
        still = still + 1
        r = 0.0
      else
        still = 0
        local okT, dt = nat("getFrameTime")
        local step = CLOSE_SPEED * ((okT and type(dt) == "number" and dt > 0) and math.min(dt, 0.1) or 0.016)
        r = r > 0 and math.max(0.0, r - step) or math.min(0.0, r + step)
      end
      nat("doorSystemSetOpenRatio", h, r, false, true)
      lsmp.wait(0)
    end
    if closing[h] ~= token then return end
    closing[h] = nil
    lockClosed(h)
  end)
end

-- One door leaf: the game's door system when it exists; otherwise the object
-- is found and frozen (closed position kept).
local function apply(id, i, leaf, locked)
  local h = leafHash(id, i)
  local c = leaf.coords
  local okReg, reg = nat("isDoorRegisteredWithSystem", h)
  if okReg then
    if not reg then
      nat("addDoorToSystem", h, modelHash(leaf.model), c.x, c.y, c.z, false, false, true)
      applied[h] = nil
    end
    if applied[h] ~= locked then
      applied[h] = locked
      if locked then
        closeThenLock(h)
      else
        closing[h] = nil
        nat("doorSystemSetDoorState", h, 0, false, true)
      end
    end
    return
  end
  local okObj, obj = nat("getClosestObjectOfType", c.x, c.y, c.z, 1.2, modelHash(leaf.model), false, false, false)
  if okObj and obj and obj ~= 0 then
    if locked then
      leaf.heading = leaf.heading or select(2, nat("getEntityHeading", obj))
      if leaf.heading then nat("setEntityHeading", obj, leaf.heading) end
    end
    nat("freezeEntityPosition", obj, locked)
  end
end

-- The game object of a leaf (nil if not streamed in).
local function leafObject(leaf)
  local ok, obj = nat("getClosestObjectOfType", leaf.coords.x, leaf.coords.y, leaf.coords.z, 1.2, modelHash(leaf.model), false, false, false)
  return ok and obj and obj ~= 0 and obj or nil
end

-- The state written at the middle of the door (between both leaves of a
-- double door). The middle is measured on the closed door: measured again
-- each time it locks, kept while it is open (the leaf turns).
local function measure(d)
  local sx, sy, sz, n = 0, 0, 0, 0
  for _, leaf in ipairs(d.doors) do
    local obj = leafObject(leaf)
    local c = obj and RLX.GetEntityCenter(obj, modelHash(leaf.model))
    if not c then return nil end
    sx, sy, sz, n = sx + c.x, sy + c.y, sz + c.z, n + 1
  end
  if n == 0 then return nil end
  return { x = sx / n, y = sy / n, z = sz / n }
end

local function label(id, d, locked)
  if not DoorConfig.stateDistance or DoorConfig.stateDistance <= 0 then return end
  local l = labels[id] or {}
  labels[id] = l
  local now = lsmp.nowMs()
  if locked and not l.wasLocked then l.lockedAt = now end
  l.wasLocked = locked
  -- Measured on the closed door: during the 3 s after it locks (it may still
  -- be closing), or once if it was never measured.
  if not l.center or (locked and l.lockedAt and now - l.lockedAt < 3000) then
    local c = measure(d)
    if c and (not l.center or math.abs(c.x - l.center.x) + math.abs(c.y - l.center.y) + math.abs(c.z - l.center.z) > 0.02) then
      l.center, l.shown = c, nil
    end
  end
  if not l.center or l.shown == locked then return end
  l.shown = locked
  RLX.Add3DText("state_" .. id, l.center, locked and T("state_locked") or T("state_open"), { distance = DoorConfig.stateDistance, scale = 0.36 })
end

local function forget(door)
  for i in ipairs(door.doors) do
    local h = leafHash(door.id, i)
    closing[h] = nil
    if applied[h] ~= nil then nat("doorSystemSetDoorState", h, 0, false, true) end
    nat("removeDoorFromSystem", h)
    applied[h] = nil
  end
  if labels[door.id] and labels[door.id].shown ~= nil then RLX.Remove3DText("state_" .. door.id) end
  labels[door.id] = nil
end

-- Doors within 60 m, twice a second (a state change comes at once below).
lsmp.createThread(function()
  local list = lsmp.callServer("rlx_doorlock:list")
  for _, d in ipairs(type(list) == "table" and list or {}) do doors[d.id] = d end
  while true do
    local me = getEntityCoords(playerPedId(), true)
    for id, d in pairs(doors) do
      local dx, dy = me.x - d.center.x, me.y - d.center.y
      if dx * dx + dy * dy < 3600 then
        local locked = isLocked(id)
        for i, leaf in ipairs(d.doors) do apply(id, i, leaf, locked) end
        label(id, d, locked)
      end
    end
    lsmp.wait(500)
  end
end)

lsmp.on("metaChange", function(_, _, k, value)
  local id = k:match("^rlx_doorlock:(.+)$")
  local d = id and doors[id]
  if not d then return end
  for i, leaf in ipairs(d.doors) do apply(id, i, leaf, value == true) end
  label(id, d, value == true)
end, { scope = "global" })

lsmp.onServer("rlx_doorlock:set", function(d) if doors[d.id] then forget(doors[d.id]) end doors[d.id] = d end)
lsmp.onServer("rlx_doorlock:remove", function(id) if doors[id] then forget(doors[id]) end doors[id] = nil end)

-- The click of the lock, and the hand on the key for the one who turns it.
lsmp.onServer("rlx_doorlock:sound", function(c, locked)
  nat("playSoundFromCoord", -1, locked and "Door_Close" or "Door_Open", c.x, c.y, c.z, "Lowrider_Super_Mod_Garage_Sounds", false, 8, false)
end)
lsmp.onServer("rlx_doorlock:used", function()
  lsmp.createThread(function()
    RLX.PlayAnim("anim@heists@keycard@", "exit", { flag = 48, duration = 1000 })
  end)
end)

lsmp.on("resourceStop", function(name)
  if name ~= lsmp.getResourceName() then return end
  for _, d in pairs(doors) do forget(d) end
end)

---------------------------------------------------------------------------
-- /doorcreate: aim at the door (or both leaves), then the form
---------------------------------------------------------------------------

local creating = false

-- Outlines: the aimed object in blue, the chosen leaves in green.
local AIM, PICKED = { color = "#3d8bff", width = 3 }, { color = "#3ddc84", width = 4 }
local function outline(ent, style) if ent then RLX.Highlight(ent, style) end end
local function unoutline(ent) if ent then RLX.Unhighlight(ent) end end

local function create()
  if creating then return end
  if lsmp.callServer("rlx_doorlock:canManage") ~= true then return RLX.ShowNotification(T("refused", "permission"), "error") end
  creating = true
  RLX.ShowKeyHints({ { keys = { 38 }, label = T("hint_pick") }, { keys = { 201 }, label = T("hint_done") }, { keys = { 202 }, label = T("hint_cancel") } })
  local leaves, handles, picked, models = {}, {}, {}, {}
  local finished, lastAim = false, nil
  local function clearOutlines()
    unoutline(lastAim)
    for _, h in ipairs(handles) do unoutline(h) end
  end
  while not finished do
    lsmp.wait(0)
    RLX.ShowHelp(T("aim"), 100)
    -- Never getEntityModel on an aimed handle (it can crash the game): info.model.
    local ent, info = RLX.GetAimedEntity(12.0, { types = { "object" } })
    if ent and not (info and info.model) then ent = nil end -- model not read yet (next frame)
    if ent ~= lastAim then
      if lastAim and not picked[lastAim] then unoutline(lastAim) end
      if ent and not picked[ent] then outline(ent, AIM) end
      lastAim = ent
    end
    if isControlJustPressed(0, 38) then
      if not ent then
        RLX.ShowNotification(T("not_door"), "error")
      elseif not picked[ent] then
        local c = getEntityCoords(ent, false)
        leaves[#leaves + 1] = { model = info.model, coords = { x = c.x, y = c.y, z = c.z } }
        handles[#handles + 1], picked[ent] = ent, true
        models[ent] = info.model
        outline(ent, PICKED)
        RLX.ShowNotification(T("picked_door", #leaves), "success", 1500)
        if #leaves >= 2 then finished = true end
      end
    elseif isControlJustPressed(0, 201) and #leaves > 0 then
      finished = true
    elseif isControlJustPressed(0, 202) or isControlJustPressed(0, 177) then
      creating = false
      clearOutlines()
      RLX.HideKeyHints()
      return RLX.ShowNotification(T("cancelled"), "info")
    end
  end
  -- The middle of the door (both leaves): where "[E]" and "Locked" stand.
  local center
  do
    local sx, sy, sz, n = 0, 0, 0, 0
    for _, h in ipairs(handles) do
      local c = RLX.GetEntityCenter(h, models[h])
      if c then sx, sy, sz, n = sx + c.x, sy + c.y, sz + c.z, n + 1 end
    end
    if n == #handles and n > 0 then center = { x = sx / n, y = sy / n, z = sz / n } end
  end
  clearOutlines()
  RLX.HideKeyHints()
  local values = RLX.Input({
    title = T("form_title"),
    fields = {
      { name = "label", label = T("form_label"), type = "text", required = true },
      { name = "job", label = T("form_job"), type = "text" },
      { name = "item", label = T("form_item"), type = "text" },
      { name = "locked", label = T("form_locked"), type = "select", options = { { label = T("opt_locked"), value = "1" }, { label = T("opt_open"), value = "0" } } },
      { name = "autoLock", label = T("form_autolock"), type = "number", min = 0, max = 3600 },
    },
  })
  creating = false
  if not values then return RLX.ShowNotification(T("cancelled"), "info") end
  local res = lsmp.callServer("rlx_doorlock:create", {
    label = values.label, job = values.job, item = values.item ~= "" and values.item or nil,
    locked = values.locked ~= "0", autoLock = tonumber(values.autoLock), doors = leaves, center = center,
  })
  if type(res) == "table" and res.ok then
    RLX.ShowNotification(T("created", res.label), "success")
  else
    RLX.ShowNotification(T("refused", tostring(type(res) == "table" and res.err or res)), "error")
  end
end

RLX.RegisterCommand("doorcreate", { help = T("create_help") }, function() lsmp.createThread(create) end)
