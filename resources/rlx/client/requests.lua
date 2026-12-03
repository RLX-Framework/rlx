-- RLX (client): the cards of RLX.RequestPlayer (server/requests.lua). The card
-- is drawn by the interface resource (local event "rlx:ui:request"); the
-- answer comes from the key actions requestAccept / requestDeny.

if lsmp.gameType() ~= "MP" then return end

local current = nil -- { id, untilAt }

local function show(r)
  local accept, deny = Keys.display("requestAccept") or "Y", Keys.display("requestDeny") or "N"
  if Client.provider("ui") then
    lsmp.emit("rlx:ui:request", { id = r.id, title = r.title, text = r.text, icon = r.icon, timeout = r.timeout, accept = accept, deny = deny, waiting = r.waiting or 0 })
  else
    Client.notify((r.title ~= "" and (r.title .. ": ") or "") .. r.text .. ("  [%s] %s / [%s] %s"):format(accept, L("request_accept"), deny, L("request_deny")), "info", r.timeout * 1000)
  end
end

local function close(id)
  if not current or current.id ~= id then return end
  current = nil
  lsmp.emit("rlx:ui:request", { id = id, close = true })
end

lsmp.onServer("rlx:request", function(r)
  if type(r) ~= "table" then return end
  current = { id = r.id, untilAt = lsmp.getTickCount() + (r.timeout or 15) * 1000 }
  show(r)
  pcall(function() playSoundFrontend(-1, "Text_Arrive_Tone", "Phone_SoundSet_Default", true) end)
end)
lsmp.onServer("rlx:requestClose", function(id) close(id) end)
-- Another request arrived behind the one shown: the card says how many wait.
lsmp.onServer("rlx:requestWaiting", function(n) if current then lsmp.emit("rlx:ui:request", { id = current.id, waiting = n, update = true }) end end)

local function answer(yes)
  if not current then return end
  local id = current.id
  lsmp.emitServer("rlx:requestAnswer", id, yes)
  -- GTA's own sounds: select / back.
  pcall(function() playSoundFrontend(-1, yes and "SELECT" or "BACK", "HUD_FRONTEND_DEFAULT_SOUNDSET", true) end)
  close(id)
end

lsmp.on("rlx:key", function(name, down)
  if not down or not current then return end
  if name == "requestAccept" then answer(true) elseif name == "requestDeny" then answer(false) end
end)

lsmp.createThread(function()
  while true do
    lsmp.wait(500)
    if current and lsmp.getTickCount() > current.untilAt + 1000 then close(current.id) end
  end
end)
