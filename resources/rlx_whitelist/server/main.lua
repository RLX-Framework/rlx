-- RLX Whitelist: the server's whitelist, managed in game or in the console.
-- Built on the LS:MP whitelist (the same as in the admin panel): a player who
-- is not on the list cannot connect.
--
--   /whitelist status
--   /whitelist on | off
--   /whitelist add <LS:MP account number> [note]
--   /whitelist addplayer <connected player id>
--   /whitelist remove <LS:MP account number>
--   /whitelist add name <nickname>     /whitelist add ip <address>
-- Permission: rlx.command.whitelist.

-- This resource changes nothing in the game through RLX (rlx rights in the console).
RLX.DeclareRights({})

local TYPES = { lsmp = true, name = true, ip = true }

local function state() return lsmp.isWhitelistEnabled() and T("on") or T("off") end

local function failure(what)
  local code = lsmp.getLastError()
  if code == "permission" then return T("no_capability", what) end
  if code == "exists" then return T("exists") end
  if code == "not-found" then return T("not_found") end
  if code == "invalid" then return T("invalid") end
  return T("failed", what, tostring(code or "?"))
end

-- "123456789012" -> "lsmp", 123456789012 ; "name", "Alex" -> "name", "Alex".
local function target(a, b)
  if a and TYPES[a:lower()] and b then return a:lower(), b end
  -- An LS:MP account number is long: a small number is surely a player id.
  if a and a:match("^%d+$") then return "lsmp", a end
  return nil
end

RLX.RegisterCommand("whitelist", {
  help = T("help"),
  permission = "rlx.command.whitelist",
  params = {
    { name = "action", type = "string" },
    { name = "value", type = "text", optional = true },
  },
}, function(ctx, args)
  local action = args.action:lower()
  local words = {}
  for w in tostring(args.value or ""):gmatch("%S+") do words[#words + 1] = w end

  if action == "status" then
    return ctx.reply(T("state", state()), "info")
  end

  if action == "on" or action == "off" then
    lsmp.setWhitelistEnabled(action == "on")
    if lsmp.getLastError() == "permission" then return ctx.reply(failure(T("w_enable")), "error") end
    RLX.Log("admin", T("state", state()), ctx.source and lsmp.getPlayerName(ctx.source) or "console", "admin")
    return ctx.reply(T("state", state()), "success")
  end

  if action == "addplayer" then
    local id = math.tointeger(tonumber(words[1] or ""))
    local lsmpId = id and lsmp.getPlayerLsmpId(id)
    if not lsmpId then return ctx.reply(T("no_player"), "error") end
    local name = lsmp.getPlayerName(id) or ""
    if lsmp.addToWhitelist("lsmp", tostring(lsmpId), name) then
      RLX.Log("admin", T("log_added"), name .. " (" .. lsmpId .. ")", "admin")
      return ctx.reply(T("added_player", name, lsmpId), "success")
    end
    return ctx.reply(failure(T("w_add")), "error")
  end

  if action == "add" or action == "remove" then
    local kind, value = target(words[1], words[2])
    if not kind then return ctx.reply(T("usage", action), "error") end
    if kind == "lsmp" and #tostring(value) < 6 then
      return ctx.reply(T("looks_like_id", value), "error")
    end
    local ok
    if action == "add" then
      local note = table.concat(words, " ", kind == "lsmp" and words[1]:match("^%d+$") and 2 or 3)
      ok = lsmp.addToWhitelist(kind, value, note ~= "" and note or nil)
    else
      ok = lsmp.removeFromWhitelist(kind, value)
    end
    if not ok then return ctx.reply(failure(action == "add" and T("w_add") or T("w_remove")), "error") end
    RLX.Log("admin", action == "add" and T("log_added") or T("log_removed"), kind .. ": " .. tostring(value), "admin")
    return ctx.reply(action == "add" and T("added", kind, value) or T("removed", kind, value), "success")
  end

  ctx.reply(T("actions"), "error")
end)

-- At start, the config can force the whitelist state.
if WhitelistConfig.enabledOnStart ~= nil then
  lsmp.setWhitelistEnabled(WhitelistConfig.enabledOnStart == true)
  if lsmp.getLastError() == "permission" then
    lsmp.warn("[rlx_whitelist] give this resource the players.whitelist capability in the admin panel")
  end
end
lsmp.log("[rlx_whitelist] whitelist " .. (lsmp.isWhitelistEnabled() and "on" or "off"))