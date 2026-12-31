-- RLX Chat (server): checks and broadcasts messages, runs commands.
--
-- Other resources (server):
--   lsmp.emit("chat:broadcast", "Restart in 5 minutes")
--   lsmp.emit("chat:sendTo", source, "Bank", "Transfer received", "#2fbf71")

-- This resource changes nothing in the game through RLX (rlx rights in the console).
RLX.DeclareRights({})

local MAX_LENGTH = 200
local RATE_COUNT, RATE_WINDOW = 5, 6000
local recent = {}

local function clean(text)
  text = tostring(text or ""):gsub("[%c]", " ")
  text = text:gsub("^%s+", ""):gsub("%s+$", "")
  if utf8.len(text) and utf8.len(text) > MAX_LENGTH then
    text = text:sub(1, utf8.offset(text, MAX_LENGTH + 1) - 1)
  end
  return text
end

local function allowed(src)
  local now = lsmp.getTickCount()
  local list = {}
  for _, t in ipairs(recent[src] or {}) do
    if now - t < RATE_WINDOW then list[#list + 1] = t end
  end
  if #list >= RATE_COUNT then recent[src] = list; return false end
  list[#list + 1] = now
  recent[src] = list
  return true
end

local function send(target, author, text, color)
  local msg = { author = author or "", text = text, color = color }
  if target == -1 then lsmp.emitAllClients("chat:message", msg) else lsmp.emitClient(target, "chat:message", msg) end
end

lsmp.onClient("chat:say", function(src, payload)
  if type(payload) ~= "string" then return end
  local text = clean(payload)
  if text == "" then return end
  if not allowed(src) then
    send(src, "", T("too_fast"), "#ff5a5f")
    return
  end
  -- A command: run with the player's permissions.
  if text:sub(1, 1) == "/" then
    local line = text:sub(2)
    local name = line:match("^(%S+)") or ""
    local res = lsmp.executeCommand(src, line)
    if res == "unknown" or res == "invalid" then
      send(src, "", T("unknown", name), "#ff5a5f")
    elseif res == "denied" then
      send(src, "", T("denied", name), "#ff5a5f")
    end
    return
  end
  -- The character's name if the player chose one, else their LS:MP name.
  local xPlayer = RLX.GetPlayer(src)
  local author = (xPlayer and xPlayer.name) or lsmp.getPlayerName(src) or ("#" .. src)
  lsmp.log(author .. ": " .. text)
  send(-1, author, text)
end)

lsmp.on("chat:broadcast", function(text)
  text = clean(text)
  if text ~= "" then send(-1, "", text, "#9aa3b5") end
end)

lsmp.on("chat:sendTo", function(src, author, text, color)
  text = clean(text)
  if text ~= "" then send(src, author, text, color) end
end)

lsmp.on("playerLeave", function(src) recent[src] = nil end)

-- Server console: say Hello everyone
lsmp.registerCommand("say", { help = T("say_help"), restricted = true }, function(_, raw)
  local text = clean(raw)
  if text ~= "" then send(-1, T("server"), text, "#ffb020") end
end)
