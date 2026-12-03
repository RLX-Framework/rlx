-- RLX (client): relay to the interface resource (rlx_ui or yours).
--
-- Contract of a "ui" resource (see README.md): it announces itself with
-- RLX.RegisterProvider("ui") (and "notify" if it shows notifications),
-- then answers these local calls (client-side lsmp.onCall):
--   "rlx:ui:menu" (opts)     -> chosen value | nil
--   "rlx:ui:input" (opts)    -> { [name] = value } | nil
--   "rlx:ui:confirm" (opts)  -> true | false
--   "rlx:ui:progress" (opts) -> true (finished) | false (cancelled)
--   "rlx:ui:cancelProgress"  -> true if a bar was running
-- and listens to the local events "rlx:notify" (text, kind, ms) and
-- "rlx:ui:textui" (text | nil).

if lsmp.gameType() ~= "MP" then return end

UIK = {}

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

local warned = {}
local function forward(kind, opts, fallback)
  if not Client.provider("ui") then
    if not warned[kind] then
      warned[kind] = true
      lsmp.warn("[RLX] no interface resource (rlx_ui): " .. kind .. " not possible")
    end
    return fallback
  end
  local res, err = lsmp.call({ name = "rlx:ui:" .. kind, timeoutMs = 300000 }, opts)
  if err then
    lsmp.warn("[RLX] interface " .. kind .. ": " .. tostring(err))
    return fallback
  end
  if res == lsmp.null then return fallback end
  return res
end

function UIK.menu(opts) return forward("menu", type(opts) == "table" and opts or {}, nil) end
function UIK.input(opts) return forward("input", type(opts) == "table" and opts or {}, nil) end
function UIK.confirm(opts)
  if type(opts) == "string" then opts = { text = opts } end
  return forward("confirm", type(opts) == "table" and opts or {}, false) == true
end
-- Progress bar, with what the character does meanwhile :
--   { duration, label,
--     anim = { dict, clip, flag = 49 } | scenario = "PROP_HUMAN_BUM_BIN",
--     prop = { model, bone = 28422, offset = { x, y, z }, rotation = { x, y, z } } (or a list of 2),
--     disable = { move = true, car = true, combat = true },
--     canCancel = true }   -- cancelled by the cancel key, death, a fall (ragdoll)
-- -> true (finished) | false (cancelled).
-- The interface resource (rlx_ui) plays the animation, blocks the controls and
-- reads the cancel key; the core adds the props, held for everyone to see
-- (server/fx.lua), the scenario, and the cancel on death or a fall.
-- Without an interface, the core does it all.
local CONTROLS = {
  move = { 30, 31, 32, 33, 34, 35, 21, 22, 36, 44 },
  car = { 59, 60, 63, 64, 71, 72, 75, 76 },
  combat = { 24, 25, 37, 45, 47, 58, 140, 141, 142, 143, 257, 263, 264 },
}
local running = nil

local function propList(props)
  if type(props) == "table" and props.model then props = { props } end
  if type(props) ~= "table" then return nil end
  local list = {}
  for i = 1, math.min(#props, 2) do
    local p = props[i]
    if type(p) == "table" and type(p.model) == "string" then
      list[#list + 1] = { model = p.model, bone = Util.toInt(p.bone) or 28422, offset = Util.vec(p.offset) or false, rotation = Util.vec(p.rotation) or false }
    end
  end
  return #list > 0 and list or nil
end

-- Without an interface: blocked controls and the cancel key (Backspace) here.
lsmp.onTick(function()
  local run = running
  if not run or not run.local_ then return end
  local d = run.opts.disable or { move = true, car = true, combat = true }
  for name, list in pairs(CONTROLS) do
    if d[name] then for _, c in ipairs(list) do nat("disableControlAction", 0, c, true) end end
  end
  if run.opts.canCancel ~= false and (nat("isControlJustPressed", 0, 194) or nat("isDisabledControlJustPressed", 0, 194)) then
    run.cancelled = true
  end
end)

function UIK.progress(opts)
  if type(opts) ~= "table" then return false end
  if running then return false end
  local withUi = Client.provider("ui") and true or false
  local run = { opts = opts, cancelled = false, local_ = not withUi }
  running = run
  local ped = playerPedId()
  if type(opts.scenario) == "string" and type(opts.anim) ~= "table" then
    nat("taskStartScenarioInPlace", ped, opts.scenario, 0, true)
    run.task = true
  elseif not withUi and type(opts.anim) == "table" and type(opts.anim.dict) == "string" then
    run.task = Game.playAnim(opts.anim.dict, opts.anim.clip, { flag = Util.toInt(opts.anim.flag) or 49 })
  end
  local props = propList(opts.prop)
  if props then run.props = lsmp.callServer("rlx:progressProps", props) == true end
  -- Death, or a fall that starts during the bar: cancelled.
  local fallen = nat("isPedRagdoll", ped) == true
  lsmp.createThread(function()
    while running == run do
      if not run.cancelled then
        local now = nat("isPedRagdoll", playerPedId()) == true
        if Client.dead or (opts.canCancel ~= false and now and not fallen) then run.cancelled = true end
        fallen = fallen and now
      end
      if run.cancelled then
        if withUi then forward("cancelProgress", {}, false) end
        break
      end
      lsmp.wait(100)
    end
  end)
  local ok
  if withUi then
    local plain = {}
    for k, v in pairs(opts) do if k ~= "prop" and k ~= "scenario" then plain[k] = v end end
    ok = forward("progress", plain, false) == true
  else
    -- Without an interface: wait for the duration anyway, the action happens.
    local untilAt = lsmp.getTickCount() + math.max(0, Util.toInt(opts.duration) or 0)
    while lsmp.getTickCount() < untilAt and not run.cancelled do lsmp.wait(50) end
    ok = not Client.dead
  end
  running = nil
  if run.task then pcall(Game.stopAnim) end
  if run.props then lsmp.emitServer("rlx:progressPropsDone") end
  return ok and not run.cancelled
end
function UIK.cancelProgress()
  local had = running ~= nil
  if running then running.cancelled = true end
  if not Client.provider("ui") then return had end
  return forward("cancelProgress", {}, false) == true or had
end

-- A dialog with a character (NPC): its name, what it says, the answers.
--   { title = "Mechanic", text = "What can I do for you?", entity = handle | netId = n,
--     options = { { label = "Repair my car", value = "repair", icon = "car" } }, camera = true }
-- -> value | nil (closed). With an entity, the camera turns to its face.
function UIK.dialog(opts)
  if type(opts) ~= "table" then return nil end
  local entity = opts.entity
  if not entity and opts.netId then
    local ok, h = pcall(lsmp.getEntityFromNetId, Util.toInt(opts.netId))
    entity = ok and h ~= 0 and h or nil
  end
  local focus = entity and opts.camera ~= false and Cinema.focus(entity) or nil
  local res = nil
  if Client.provider("ui") then
    res = forward("dialog", { title = opts.title, text = opts.text, options = opts.options, icon = opts.icon }, nil)
  end
  if focus then Cinema.unfocus(focus) end
  return res
end
-- Skill check (lockpicking, crafting...): true if the player made it, false
-- otherwise (without an interface: true).
--   { difficulty = "easy" | "medium" | "hard" | { "easy", "hard" } (several rounds), keys = { "E" } }
function UIK.skillCheck(opts)
  if type(opts) ~= "table" then opts = { difficulty = opts } end
  if not Client.provider("ui") then return true end
  return forward("skillcheck", opts, false) == true
end
-- Radial menu around the cursor: { items = { { label, value, icon } } } -> value | nil.
function UIK.radial(opts)
  if type(opts) ~= "table" then return nil end
  if opts.items == nil and #opts > 0 then opts = { items = opts } end
  return forward("radial", opts, nil)
end
function UIK.showTextUI(text, control) return Client.showTextUI(text, control) end
function UIK.hideTextUI() return Client.showTextUI(nil) end

-- The server opens an interface for this player.
lsmp.onCall("rlx:ui", function(kind, opts)
  if kind == "menu" then return UIK.menu(opts) end
  if kind == "input" then return UIK.input(opts) end
  if kind == "confirm" then return UIK.confirm(opts) end
  if kind == "progress" then return UIK.progress(opts) end
  if kind == "skillcheck" then return UIK.skillCheck(opts) end
  if kind == "radial" then return UIK.radial(opts) end
  if kind == "dialog" then return UIK.dialog(opts) end
  if kind == "camera" then return Cinema.play(opts) end
  if kind == "countdown" then return Cinema.countdown(opts) end
  return nil
end)

lsmp.onServer("rlx:textui", function(text) Client.showTextUI(text) end)

lsmp.on("rlx:playerLogout", function() UIK.cancelProgress() end)
