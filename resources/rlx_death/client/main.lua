-- RLX Death: unconsciousness screen and respawn at the hospital.
-- The core says when the player dies ("rlx:dead", delay) and comes back
-- ("rlx:alive"); RLX.Respawn() is called when the player presses E
-- after the delay (the server checks again). Replaceable by your
-- ambulance resource: disable this one, the core will respawn by itself or let
-- your resource handle it (Config.Modules.death = false).

if lsmp.gameType() ~= "MP" then return end

local PAGE_URL = "rsc://rlx_death/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 15 }), PAGE_URL)
local dead, readyAt, busy = false, nil, false

page:on("load", function()
  local lang = RLX.GetLocale() or "en"
  page:emit("init", { texts = Locales[lang] or Locales.en })
end)

lsmp.on("rlx:dead", function(seconds)
  dead = true
  readyAt = lsmp.getTickCount() + (tonumber(seconds) or 0) * 1000
  page:emit("show", seconds)
end)

lsmp.on("rlx:alive", function()
  dead, readyAt = false, nil
  page:emit("hide")
end)

-- A line under the countdown, for other resources (an ambulance resource:
-- "[H] Call for help"): lsmp.emit("rlx_death:hint", text) on the client, nil
-- to clear it.
lsmp.on("rlx_death:hint", function(text)
  page:emit("hint", text ~= nil and tostring(text):sub(1, 160) or nil)
end)

lsmp.on("rlx:playerLogout", function()
  dead, readyAt = false, nil
  page:emit("hide")
end)

lsmp.onTick(function()
  if not dead or not readyAt or busy then return end
  if lsmp.getTickCount() < readyAt then return end
  if readyAt > 0 then
    page:emit("ready")
    readyAt = 0
  end
  if isControlJustPressed(0, DeathConfig.respawnKey) or isDisabledControlJustPressed(0, DeathConfig.respawnKey) then
    busy = true
    lsmp.createThread(function()
      RLX.Respawn()
      busy = false
    end)
  end
end)

RLX.RegisterProvider("death")
