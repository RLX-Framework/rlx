-- RLX: log (logs module).
--   * one file per day in rlx's data folder (Config.Logs.file);
--   * Discord: one webhook per category (ServerConfig.webhooks), messages
--     grouped every 2 s (10 at most per send) to stay under the
--     Discord limits.
-- Any resource: RLX.Log("garage", "Vehicle stored", "John stored ABC123").
-- The framework logs by itself: arrivals, characters, big movements
-- of money, gifts, deaths, administration commands.

Logs = { queues = {}, dir = nil }

local COLORS = { info = 3447003, success = 3066993, warning = 15105570, error = 15158332, admin = 10181046 }

local function enabled() return Modules.on("logs") end

local function day()
  local ok, d = pcall(os.date, "%Y-%m-%d")
  return ok and d or "journal"
end

local function stamp()
  local ok, d = pcall(os.date, "%H:%M:%S")
  return ok and d or tostring(lsmp.nowMs())
end

local function writeFile(category, title, message)
  if not Config.Logs.file then return end
  lsmp.createThread(function()
    if not Logs.dir then
      Logs.dir = lsmp.getDataPath() .. "/logs"
      lsmp.fs.mkdir(Logs.dir, { recursive = true })
    end
    local line = ("[%s] [%s] %s%s\n"):format(stamp(), category, title, message ~= "" and (" : " .. message) or "")
    lsmp.fs.writeFile(Logs.dir .. "/" .. day() .. ".log", line, { append = true })
  end)
end

-- category: free text ("money", "admin", "garage"...). kind: info,
-- success, warning, error, admin (color). fields: { { name, value } }.
function Logs.write(category, title, message, kind, fields)
  if not enabled() then return false end
  category = tostring(category or "default")
  title = tostring(title or "")
  message = tostring(message or "")
  writeFile(category, title, message)
  local hooks = ServerConfig.webhooks or {}
  local url = hooks[category]
  if url == nil or url == "" then url = hooks.default end
  if type(url) ~= "string" or not url:match("^https://") then return true end
  local embed = {
    title = title:sub(1, 250),
    description = message:sub(1, 3900),
    color = COLORS[kind] or COLORS.info,
    footer = { text = category },
  }
  if type(fields) == "table" and #fields > 0 then
    local f = {}
    for i, x in ipairs(fields) do
      if i > 20 then break end
      f[#f + 1] = { name = tostring(x.name or "-"):sub(1, 250), value = tostring(x.value or "-"):sub(1, 1000), inline = x.inline ~= false }
    end
    embed.fields = f
  end
  local q = Logs.queues[url] or {}
  q[#q + 1] = embed
  Logs.queues[url] = q
  return true
end

function Logs.flush()
  for url, q in pairs(Logs.queues) do
    if #q > 0 then
      local batch = {}
      for i = 1, math.min(10, #q) do batch[i] = table.remove(q, 1) end
      local res, err = lsmp.http.post(url, { json = { username = ServerConfig.webhookName or "RLX", embeds = batch }, timeoutMs = 10000 })
      if not res or not res.ok then
        lsmp.warn("[RLX] webhook: " .. tostring(err or (res and res.status)))
      end
    end
  end
end

function Logs.init()
  if not enabled() then return end
  setInterval(function()
    local any = false
    for _, q in pairs(Logs.queues) do if #q > 0 then any = true end end
    if any then lsmp.createThread(Logs.flush) end
  end, 2000)

  local function who(src)
    local P = Players[src]
    local name = lsmp.getPlayerName(src) or ("#" .. tostring(src))
    if P then return ("%s (%s, #%s, %s)"):format(P:getName(), name, tostring(src), P.citizenid) end
    return ("%s (#%s)"):format(name, tostring(src))
  end
  Logs.who = who

  lsmp.on("rlx:playerLoaded", function(src) Logs.write("joins", L("log_char_loaded"), who(src), "success") end)
  lsmp.on("rlx:playerLogout", function(src, charId, citizenid, reason)
    Logs.write("joins", L("log_char_left"), ("%s [%s]: %s"):format(lsmp.getPlayerName(src) or ("#" .. tostring(src)), citizenid, tostring(reason)), "info")
  end)
  lsmp.on("rlx:characterCreated", function(src, charId, citizenid) Logs.write("joins", L("log_char_created"), ("%s: %s"):format(who(src), tostring(citizenid)), "success") end)
  lsmp.on("rlx:characterDeleted", function(src, charId) Logs.write("joins", L("log_char_deleted"), ("%s: #%s"):format(who(src), tostring(charId)), "warning") end)
  lsmp.on("rlx:moneyChanged", function(src, account, new, delta, reason)
    if math.abs(delta) >= (Config.Logs.moneyThreshold or 0) then
      Logs.write("money", L("log_money", (delta >= 0 and "+" or "") .. delta, account), L("log_money_detail", who(src), tostring(reason), new), delta >= 0 and "success" or "warning")
    end
  end)
  lsmp.on("rlx:itemGiven", function(src, target, item, count)
    Logs.write("items", L("log_item_given"), ("%s → %s: %d × %s"):format(who(src), who(target), count, item), "info")
  end)
  lsmp.on("rlx:playerDied", function(src, killer)
    Logs.write("deaths", L("log_death"), killer and L("log_killed_by", who(src), who(killer)) or who(src), "error")
  end)
end
