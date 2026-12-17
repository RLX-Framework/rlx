-- RLX UI: notifications, menus, inputs, confirmations, progress
-- progress and on-screen help, for the framework and every resource.
--
-- This file fulfills the core's "ui" and "notify" contract (see the rlx
-- README): to use your own interface, disable rlx_ui and answer
-- the same calls.

if lsmp.gameType() ~= "MP" then return end

local PAGE_URL = "rsc://rlx_ui/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 45 }), PAGE_URL)
local busy = nil   -- open modal screen
local bar = nil    -- progress bar running

page:on("load", function()
  local lang = RLX.GetLocale() or "en"
  page:emit("init", { texts = Locales[lang] or Locales.en, notifyPosition = UIConfig.notifyPosition })
end)
page:on("log", function(text) lsmp.log("[page] " .. tostring(text)) end)
page:on("focusLost", function()
  -- Ctrl+Alt+Backspace: the open screen is cancelled.
  if busy then page:emit("modal:cancel") end
end)

---------------------------------------------------------------------------
-- Notifications and help
---------------------------------------------------------------------------

lsmp.on("rlx:notify", function(text, kind, ms, extra) page:emit("notify", tostring(text or ""), kind or "info", ms or 0, type(extra) == "table" and extra or false) end)
lsmp.on("rlx:ui:timer", function(t) page:emit("timer", t) end)
-- Requests between players (RLX.RequestPlayer) and sounds (RLX.PlayAudio).
lsmp.on("rlx:ui:request", function(r) page:emit("request", r) end)
lsmp.on("rlx:ui:audio", function(a) page:emit("audio", a) end)
page:on("audio:ended", function(id) lsmp.emit("rlx:audioEnded", id) end)
lsmp.on("rlx:ui:textui", function(text) page:emit("textui", text) end)
lsmp.on("rlx:ui:keyhints", function(list) page:emit("keyhints", list) end)
lsmp.on("rlx:ui:card", function(card) page:emit("card", card) end)

---------------------------------------------------------------------------
-- Menus, inputs, confirmations
---------------------------------------------------------------------------

-- keepInput = true (menus): the player keeps the game (driving, walking); the
-- menu is driven with the arrows, Enter and Backspace, read here.
local navMenu = nil
local function modal(kind, opts)
  if busy then page:emit("modal:cancel") end
  local me = {}
  busy = me
  opts = type(opts) == "table" and opts or {}
  local keep = kind == "menu" and (opts.keepInput == true or (opts.keepInput == nil and UIConfig.menusKeepControl ~= false))
  if keep then
    navMenu = me
    if opts.keepInput == nil then opts.keepInput = true end
  else
    page:setFocus(true)
  end
  local res, err = page:call({ name = "modal:" .. kind, timeoutMs = 300000 }, opts)
  if navMenu == me then navMenu = nil end
  if busy == me then
    busy = nil
    if not keep then page:setFocus(false) end
  end
  if err or res == lsmp.null then return nil end
  return res
end

lsmp.onCall("rlx:ui:menu", function(opts) return modal("menu", opts) end)
lsmp.onCall("rlx:ui:input", function(opts) return modal("input", opts) end)
lsmp.onCall("rlx:ui:confirm", function(opts) return modal("confirm", opts) == true end)
-- Skill check (keyboard to the page for a moment) and radial menu (mouse).
lsmp.onCall("rlx:ui:skillcheck", function(opts) return modal("skillcheck", opts) == true end)
lsmp.onCall("rlx:ui:radial", function(opts) return modal("radial", opts) end)
-- Dialog with a character (the core turns the camera to its face).
lsmp.onCall("rlx:ui:dialog", function(opts) return modal("dialog", opts) end)

-- RLX settings (keys): the page changes a key, the core keeps it.
lsmp.onCall("rlx:ui:settings", function(opts) return modal("settings", opts) end)
page:on("keys:setByCode", function(name, code, key, keyCode)
  local res = lsmp.call("rlx:keys:setByCode", name, code, key, keyCode)
  return res
end)
page:on("keys:reset", function(name)
  local res = lsmp.call("rlx:keys:set", name, nil)
  return res
end)

---------------------------------------------------------------------------
-- Progress bar: animation, blocked controls, X to cancel
---------------------------------------------------------------------------

local function playAnim(anim)
  if type(anim) ~= "table" or not anim.dict or not anim.clip then return false end
  requestAnimDict(anim.dict)
  local t = 0
  while not hasAnimDictLoaded(anim.dict) and t < 3000 do lsmp.wait(10); t = t + 10 end
  if not hasAnimDictLoaded(anim.dict) then return false end
  taskPlayAnim(playerPedId(), anim.dict, anim.clip, 8.0, -8.0, -1, anim.flag or 49, 0.0, false, false, false)
  return true
end

lsmp.onCall("rlx:ui:progress", function(opts)
  if type(opts) ~= "table" or bar then return false end
  local duration = math.max(100, math.tointeger(tonumber(opts.duration) or 3000) or 3000)
  local p = { cancelled = false, disable = opts.disable or { move = true, car = true, combat = true }, canCancel = opts.canCancel ~= false }
  bar = p
  local anim = playAnim(opts.anim)
  page:emit("progress:start", { label = opts.label and tostring(opts.label) or "", duration = duration })
  local t0 = lsmp.getTickCount()
  while lsmp.getTickCount() - t0 < duration and not p.cancelled do
    if RLX.IsDead() then p.cancelled = true end
    lsmp.wait(50)
  end
  page:emit("progress:stop", not p.cancelled)
  if anim then clearPedTasks(playerPedId()) end
  bar = nil
  return not p.cancelled
end)

lsmp.onCall("rlx:ui:cancelProgress", function()
  if bar then bar.cancelled = true; return true end
  return false
end)

-- Menu that leaves the game to the player: up/down arrows, Enter, Backspace or
-- Escape (keyboard-only frontend controls: the mouse still aims and shoots).
-- The phone and the pause menu wait while the menu is open.
local NAV = { [172] = "up", [173] = "down", [201] = "enter", [194] = "back", [202] = "back" }
local BLOCK = { 27, 199, 200, 174, 175, 176, 177 }
local held = { up = 0, down = 0 }
lsmp.onTick(function()
  if not navMenu then return end
  for _, c in ipairs(BLOCK) do disableControlAction(0, c, true) end
  local sent = {}
  for c, key in pairs(NAV) do
    disableControlAction(0, c, true)
    if isDisabledControlJustPressed(0, c) and not sent[key] then
      sent[key] = true
      page:emit("menu:key", key)
      if held[key] then held[key] = lsmp.getTickCount() + 350 end
    end
  end
  -- Arrow held: the selection keeps moving.
  local now = lsmp.getTickCount()
  for key, c in pairs({ up = 172, down = 173 }) do
    if isDisabledControlPressed(0, c) then
      if held[key] > 0 and now >= held[key] then held[key] = now + 90; page:emit("menu:key", key) end
    else
      held[key] = 0
    end
  end
end)

lsmp.onTick(function()
  local p = bar
  if not p then return end
  if p.disable.move then for _, c in ipairs({ 30, 31, 21, 22 }) do disableControlAction(0, c, true) end end
  if p.disable.car then for _, c in ipairs({ 23, 71, 72, 75 }) do disableControlAction(0, c, true) end end
  if p.disable.combat then for _, c in ipairs({ 24, 25, 37, 140, 141, 142 }) do disableControlAction(0, c, true) end end
  if p.canCancel and isControlJustPressed(0, 73) then p.cancelled = true end -- X
end)

lsmp.on("rlx:playerLogout", function()
  if bar then bar.cancelled = true end
  if busy then page:emit("modal:cancel") end
end)

-- Announce ourselves to the core: it gives us the interface and notifications.
RLX.RegisterProvider("ui")
RLX.RegisterProvider("notify")
