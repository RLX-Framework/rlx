-- RLX Target (client), with what LS:MP adds:
--   * hold Alt (action "target" of the RLX keys): an eye in the center;
--   * the LS:MP "picker" reads what is drawn under the eye (vehicle,
--     player, NPC, object, even without collision, and the position on the map
--     scenery for zones);
--   * if there are options, the eye turns blue and the list shows next to it;
--     left click: the cursor appears, click the option.
-- Optional: everything targetable also has a key or a point (E).

if lsmp.gameType() ~= "MP" then return end

local sel = (function() local ok, v = pcall(function() return lsmp.selection end) return ok and v or nil end)()
if not sel then
  lsmp.warn("[rlx_target] the LS:MP picker is not available: targeting disabled.")
  return
end

local T = RLX.Translator(Locales)

local PAGE_URL = "rsc://rlx_target/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 40 }), PAGE_URL)
-- The page draws the eye and the options; the "left click" hint is GTA's own
-- key bar (RLX.ShowKeyHints), with the player's real mouse/key icon.
page:on("load", function()
  local texts = {}
  for k, v in pairs(Locales[RLX.GetLocale() or "en"] or Locales.en) do texts[k] = v end
  texts.click = ""
  page:emit("init", { texts = texts })
end)

local active, focused, busy = false, false, false
local current = nil -- { info, options }
-- The key: action "target" of the player's settings (held; Alt by default).

local hintShown = false
local function push()
  local labels = {}
  for i, o in ipairs(current and current.options or {}) do labels[i] = { label = o.label } end
  page:emit("state", { active = active, focus = focused, options = labels })
  local want = active and not focused and #labels > 0
  if want ~= hintShown then
    hintShown = want
    if want then RLX.ShowKeyHints({ { keys = { 24 }, label = T("choose") } }) else RLX.HideKeyHints() end
  end
end

local function playerOfPed(handle)
  for _, id in ipairs(lsmp.getPlayers()) do
    if id ~= lsmp.getLocalPlayer() and lsmp.getPlayerPed(id) == handle then return id end
  end
  return nil
end

-- Vehicle, ped or object: from the model (reliable), then the game, then the picker.
local KINDS = { [1] = "ped", [2] = "vehicle", [3] = "object" }
local function call(fn, ...)
  local args = table.pack(...)
  local ok, r = pcall(function() return _ENV[fn](table.unpack(args, 1, args.n)) end)
  if ok then return r end
  return nil
end
local function entityKind(ent, picked, model)
  if model and call("isModelAVehicle", model) then return "vehicle" end
  if ent and ent ~= 0 then
    local t = call("getEntityType", ent)
    if KINDS[t] then return KINDS[t] end
    if call("isEntityAVehicle", ent) then return "vehicle" end
    if call("isEntityAPed", ent) then return "ped" end
  end
  if picked == "vehicle" or picked == "ped" or picked == "object" then return picked end
  return "object" -- a scenery object (pump, vending machine) without a type
end

-- What is under the eye, described for RLX.GetTargetOptions.
local function describe()
  local s = sel.get()
  if not s or not s.valid or not s.position then return nil end
  local me = getEntityCoords(playerPedId(), true)
  local pos = s.position
  local dx, dy, dz = pos.x - me.x, pos.y - me.y, pos.z - me.z
  local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
  if dist > TargetConfig.maxDistance then return nil end
  -- The type given by the picker is not reliable (seen in game: a car
  -- reported as "object", a pump without a type): ask the game.
  local kind = s.baked and "zone" or entityKind(s.entity, s.type, s.model)
  local info = { type = kind, model = s.model, distance = dist, coords = { x = pos.x, y = pos.y, z = pos.z } }
  if not s.baked and s.entity then
    if kind == "ped" then
      local pid = playerOfPed(s.entity)
      if pid then info.type, info.player = "player", pid end
    end
    if info.type ~= "player" then
      local ok, netId = pcall(lsmp.getNetIdFromEntity, s.entity)
      info.netId = ok and netId or nil
      if kind == "vehicle" and info.netId then info.plate = lsmp.getEntityMeta(info.netId, "rlx:plate") end
    end
  end
  return info
end

local function options(info)
  if not info then return {} end
  local list = RLX.GetTargetOptions(info) or {}
  -- Zones also work when aiming at an entity inside them.
  if info.type ~= "zone" then
    local z = RLX.GetTargetOptions({ type = "zone", coords = info.coords, distance = info.distance }) or {}
    for _, o in ipairs(z) do list[#list + 1] = o end
  end
  return list
end

-- Diagnostics (/targetdebug): what the picker sees, and why nothing is offered.
local debug, debugLines = false, nil
local function explain(s, info, opts)
  local d = RLX.GetTargetDebug and RLX.GetTargetDebug() or {}
  local lines = {
    ("picker: %s"):format(s == nil and "nothing (off?)" or (s.valid and "valid" or "nothing under the eye")),
  }
  if s and s.valid then
    lines[#lines + 1] = ("type=%s baked=%s model=%s entity=%s"):format(tostring(s.type), tostring(s.baked), tostring(s.model), tostring(s.entity))
  end
  if info then
    lines[#lines + 1] = ("distance=%.1f m netId=%s plaque=%s"):format(info.distance or -1, tostring(info.netId), tostring(info.plate))
  elseif s and s.valid then
    lines[#lines + 1] = ("trop loin (max %.1f m) ou sans position"):format(TargetConfig.maxDistance)
  end
  lines[#lines + 1] = ("options : %d / cibles connues : %s (v%s)"):format(#opts, tostring(d.count), tostring(d.version))
  for _, why in ipairs(d.reasons or {}) do lines[#lines + 1] = "  " .. why end
  return lines
end

local function setActive(on)
  if on == active then return end
  active = on
  local ok, changed = pcall(sel.setEnabled, on)
  if on and (not ok) then lsmp.warn("[rlx_target] picker: " .. tostring(changed)) end
  if on then sel.setPoint({ x = 0.5, y = 0.5 }) else current = nil end
  push()
end

local function unfocus()
  if not focused then return end
  focused = false
  page:setFocus(false)
end

local function close()
  unfocus()
  setActive(false)
end

local function refresh()
  if focused then return end -- the list no longer moves while choosing
  local info = describe()
  local opts = options(info)
  if debug then
    if RLX.SetTargetDebug then RLX.SetTargetDebug(info) end
    debugLines = explain(sel.get(), info, opts)
  end
  local before = current and #current.options or 0
  current = info and { info = info, options = opts } or nil
  if #opts > 0 or before > 0 then push() end
end

lsmp.on("selectionChange", function() if active then refresh() end end)

local function run(index)
  local c = current
  local o = c and c.options[index]
  close()
  if o then lsmp.createThread(function() RLX.RunTarget(o.key, c.info) end) end
end

local function targetDebug()
  debug = not debug
  debugLines = nil
  if RLX.SetTargetDebug then RLX.SetTargetDebug(nil) end
  RLX.ShowNotification(debug and T("debug_on") or T("debug_off"), "info")
end
-- /targetdebug: what the eye sees, and why each option is left out.
RLX.RegisterCommand("targetdebug", { help = T("debug_help") }, targetDebug)

page:on("select", function(index) run(math.tointeger(index) or 0) end)
page:on("close", close)
page:on("focusLost", close)

local lastRefresh = 0
lsmp.onTick(function()
  if busy then return end
  if not RLX.IsPlayerLoaded() or RLX.IsDead() then
    if active then close() end
    return
  end
  if debug and debugLines and active then
    for i, line in ipairs(debugLines) do
      setTextFont(4)
      setTextScale(0.0, 0.36)
      setTextColour(255, 255, 255, 235)
      setTextOutline()
      beginTextCommandDisplayText("STRING")
      addTextComponentSubstringPlayerName(line)
      endTextCommandDisplayText(0.55, 0.40 + i * 0.024)
    end
  end
  if focused then return end
  local holding = RLX.IsKeyDown("target")
  -- No targeting from a vehicle (TargetConfig.inVehicle to allow it).
  if holding and not TargetConfig.inVehicle and isPedInAnyVehicle(playerPedId(), false) then holding = false end
  if holding ~= active then setActive(holding) end
  if not active then return end
  -- No shooting, aiming or weapon wheel while targeting.
  disableControlAction(0, 24, true)
  disableControlAction(0, 25, true)
  disableControlAction(0, 37, true)
  disableControlAction(0, 140, true)
  disableControlAction(0, 141, true)
  disableControlAction(0, 142, true)
  local now = lsmp.getTickCount()
  if now - lastRefresh > 200 then lastRefresh = now; refresh() end
  -- Left click: the cursor to choose (a single option: directly).
  if isDisabledControlJustPressed(0, 24) and current and #current.options > 0 then
    if #current.options == 1 then return run(1) end
    focused = true
    page:setFocus(true)
    push()
  end
end)
