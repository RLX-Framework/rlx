-- RLX Chat (client): T to type, Enter to send, Escape to cancel.
-- A "/command" line: a client command (client-side RLX.RegisterCommand) runs
-- here if it exists, else it goes to the server.
--
-- Other resources (client):
--   lsmp.emit("chat:addMessage", { author = "Radio", text = "10-4", color = "#3d8bff" })
--   lsmp.emit("chat:system", "Grey system text")

if lsmp.gameType() ~= "MP" then return end

local CHAT_KEY = 245 -- INPUT_MP_TEXT_CHAT_ALL (T)

local PAGE_URL = "rsc://rlx_chat/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, {
  bounds = { x = 0.01, y = 0.02, width = 0.34, height = 0.38 },
  visible = true, focus = false, zIndex = 30,
}), PAGE_URL)

local typing = false

local function add(msg)
  if type(msg) == "table" and msg.text then
    page:emit("message", { author = tostring(msg.author or ""), text = tostring(msg.text), color = msg.color })
  end
end

page:on("submit", function(text)
  typing = false
  page:setFocus(false)
  text = tostring(text or "")
  if not text:match("%S") then return end
  if text:match("^%s*/") and RLX.RunCommand(text) then return end
  lsmp.emitServer("chat:say", text)
end)

page:on("focusLost", function()
  typing = false
  page:emit("close")
end)

lsmp.onServer("chat:message", add)
lsmp.on("chat:addMessage", add)
lsmp.on("chat:system", function(text) add({ author = "", text = text, color = "#9aa3b5" }) end)
lsmp.on("rlx:commands", function(list) page:emit("commands", list) end)

RLX.RegisterCommand("clearchat", { help = T("clear_help") }, function() page:emit("clear") end)

-- Suggestions as soon as the player arrives (commands already known).
lsmp.createThread(function()
  local list = RLX.GetCommands()
  if type(list) == "table" then page:emit("commands", list) end
end)

lsmp.onTick(function()
  if typing then return end
  if isControlJustPressed(0, CHAT_KEY) then
    typing = true
    page:setFocus(true)
    page:emit("open")
  end
end)
