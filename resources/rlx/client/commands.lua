-- RLX (client): every command, in the chat as in the F8 console.
--
--   * Server commands (server-side RLX.RegisterCommand): each one also becomes
--     an F8 command that sends the line to the server, run with the
--     player's permissions.
--   * Client commands (client-side RLX.RegisterCommand): the resource that
--     creates it adds it to F8; the chat finds it here (Commands.run) and runs it
--     on the spot, without going through the server.
-- The chat calls RLX.RunCommand(line): a client command if it exists,
-- otherwise the line goes to the server.

if lsmp.gameType() ~= "MP" then return end

Commands = { registered = {}, server = {}, client = {} }

-- List for the chat suggestions: server + client, sorted.
function Commands.list()
  local seen, out = {}, {}
  for _, c in ipairs(Commands.server) do
    seen[c.name] = true
    out[#out + 1] = c
  end
  for name, c in pairs(Commands.client) do
    if not seen[name] then out[#out + 1] = { name = name, help = c.help, usage = c.usage } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

local function announce() lsmp.emit("rlx:commands", Commands.list()) end

function Commands.apply(list)
  if type(list) ~= "table" then return end
  Commands.server = {}
  for _, c in ipairs(list) do
    if type(c) == "table" and type(c.name) == "string" then
      Commands.server[#Commands.server + 1] = c
      if not Commands.registered[c.name] and not Commands.client[c.name] then
        local name = c.name
        local ok = pcall(lsmp.registerCommand, name, { help = c.help ~= "" and (c.help .. (c.usage ~= "" and ("  " .. c.usage) or "")) or nil }, function(_, raw)
          lsmp.emitServer("rlx:cmd", name .. " " .. (raw or ""))
        end)
        -- A name reserved by LS:MP (devtools, disconnect...) is simply skipped.
        Commands.registered[name] = true
        if not ok then lsmp.debug("[RLX] F8 command refused: " .. name) end
      end
    end
  end
  announce()
end

-- A client resource announces its command (lib: client-side RLX.RegisterCommand).
function Commands.registerClient(name, info, resource)
  if type(name) ~= "string" or not name:match("^[%w_%.:%-]+$") then return false, "invalid name" end
  name = name:lower()
  info = type(info) == "table" and info or {}
  Commands.client[name] = { resource = resource, help = info.help and tostring(info.help) or "", usage = info.usage and tostring(info.usage) or "" }
  announce()
  return true
end

-- A chat line ("/inventory", "clearchat"...): run here if it is a
-- client command. Returns true if it was taken.
LSMP_BUILTINS = { reload = true, lua = true, js = true, slua = true, sjs = true, snippets = true, run = true, profiler = true }

function Commands.run(line)
  if type(line) ~= "string" then return false end
  line = line:gsub("^%s+", ""):gsub("^/", "")
  local name = line:match("^(%S+)")
  if not name then return false end
  -- LS:MP built-in developer commands live in the F8 console only: no script
  -- can run them. Explain instead of answering "unknown command".
  if LSMP_BUILTINS[name:lower()] then
    Client.notify(L("cmd_lsmp_builtin", "/" .. name:lower()), "info", 8000)
    return true
  end
  local c = Commands.client[name:lower()]
  if not c or lsmp.getResourceState(c.resource) ~= "started" then return false end
  local raw = line:gsub("^%S+%s*", "", 1)
  local args = {}
  for w in raw:gmatch("%S+") do args[#args + 1] = w end
  lsmp.emit("rlx:clientCommand:" .. name:lower(), args, raw)
  return true
end

function Commands.refresh()
  lsmp.createThread(function()
    local list = lsmp.callServer("rlx:commandList")
    if list then Commands.apply(list) end
  end)
end

lsmp.onServer("rlx:commands", Commands.apply)

-- /help [search]: the server sends the commands this player may run; the
-- client commands are added, and the whole list opens in a menu (choosing
-- one writes it in the chat, to copy it).
local function line(c) return "/" .. c.name .. ((c.usage or "") ~= "" and (" " .. c.usage) or "") end
lsmp.onServer("rlx:help", function(list, search)
  lsmp.createThread(function()
    local needle = type(search) == "string" and search ~= "" and search:lower():gsub("^/", "") or nil
    local all, seen = {}, {}
    for _, c in ipairs(type(list) == "table" and list or {}) do seen[c.name] = true; all[#all + 1] = c end
    for name, c in pairs(Commands.client) do
      local match = not needle or name:find(needle, 1, true) or (c.help or ""):lower():find(needle, 1, true)
      if not seen[name] and match then all[#all + 1] = { name = name, help = c.help, usage = c.usage } end
    end
    table.sort(all, function(a, b) return a.name < b.name end)
    if #all == 0 then return Client.notify(L("help_none", tostring(search)), "info") end
    if not Client.provider("ui") then
      for _, c in ipairs(all) do lsmp.emit("chat:system", line(c) .. ((c.help or "") ~= "" and (" — " .. c.help) or "")) end
      return
    end
    local items = {}
    for i, c in ipairs(all) do items[i] = { label = line(c), description = (c.help or "") ~= "" and c.help or nil, value = i } end
    local i = UIK.menu({ title = L("help_title"), subtitle = L("help_subtitle", #all), items = items })
    local c = i and all[i]
    if c then lsmp.emit("chat:system", line(c) .. ((c.help or "") ~= "" and (" — " .. c.help) or "")) end
  end)
end)

-- A resource stops: its client commands are no longer offered.
lsmp.on("resourceStop", function(name)
  local changed = false
  for cmd, c in pairs(Commands.client) do
    if c.resource == name then Commands.client[cmd] = nil; changed = true end
  end
  if changed then announce() end
end)
