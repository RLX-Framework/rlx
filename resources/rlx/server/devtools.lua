-- RLX: tools for developers.
--
--   rlx doctor               a check-up of the framework, in the console
--   rlx trace <resource>     prints every call this resource makes to RLX
--   rlx trace all | off      every resource / stop tracing
--   rlx stats                calls, failures and slow hooks per resource
--
-- Typed in the server console, or in the chat by a player with the
-- permission rlx.command.rlx. Slow hooks are reported on their own
-- (Config.Dev.slowHookMs): a hook runs during the action it watches.

DevTools = { stats = {}, tracing = {}, traceAll = false, slow = {}, warned = {} }

local function cfg() return Config.Dev or {} end

-- Calls that wait for the player (a menu, a form, a progress bar...): counted,
-- but kept out of the average time, which would say nothing about RLX.
local WAITS = {
  openMenu = true, input = true, confirm = true, progressBar = true, skillCheck = true,
  openRadial = true, openSkinMenu = true, requestPlayer = true, capturePlayerView = true,
  openDialog = true, openShop = true, openCrafting = true, craft = true,
}

local function statsOf(res)
  local s = DevTools.stats[res]
  if not s then
    s = { calls = 0, timed = 0, failures = 0, ms = 0, unknown = {}, codes = {} }
    DevTools.stats[res] = s
  end
  return s
end

-- A short, one-line view of a value for the trace.
local function brief(v, depth)
  depth = depth or 0
  local t = type(v)
  if t == "string" then return #v > 40 and ("%q"):format(v:sub(1, 37) .. "...") or ("%q"):format(v) end
  if t ~= "table" then return tostring(v) end
  if depth > 0 then return "{...}" end
  local parts, n = {}, 0
  for k, x in pairs(v) do
    n = n + 1
    if n > 4 then parts[#parts + 1] = "..."; break end
    parts[#parts + 1] = tostring(k) .. "=" .. brief(x, depth + 1)
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end

local function argList(args)
  if type(args) ~= "table" then return "" end
  local out = {}
  for i = 1, math.min(Util.toInt(args.n) or 0, 6) do out[#out + 1] = brief(args["a" .. i]) end
  return table.concat(out, ", ")
end

-- After each call of the bridge (server/api.lua).
function DevTools.called(from, fn, args, reply, ms)
  local s = statsOf(from)
  s.calls = s.calls + 1
  if not WAITS[fn] then s.timed, s.ms = s.timed + 1, s.ms + ms end
  local failed = reply.ok == false or ((reply.r1 == nil or reply.r1 == false) and reply.code ~= nil)
  if failed then
    s.failures = s.failures + 1
    local code = reply.code or "error"
    s.codes[code] = (s.codes[code] or 0) + 1
  end
  if DevTools.traceAll or DevTools.tracing[from] then
    local result
    if reply.ok == false then result = "ERROR " .. tostring(reply.err)
    elseif failed then result = "failed [" .. tostring(reply.code) .. "] " .. tostring(reply.r2)
    else result = brief(reply.r1) end
    lsmp.log(("[RLX trace] %s -> %s(%s) %d ms -> %s"):format(from, fn, argList(args), ms, result))
  end
end

-- A resource asked for a function RLX does not have (a typo, an older RLX).
function DevTools.unknown(from, fn)
  local s = statsOf(from)
  s.unknown[tostring(fn)] = (s.unknown[tostring(fn)] or 0) + 1
end

-- The time a hook took (server/hooks.lua). Over Config.Dev.slowHookMs: said
-- once a minute per hook and resource.
function DevTools.hookTime(name, res, ms)
  local limit = Util.toNumber(cfg().slowHookMs) or 5
  if limit <= 0 or ms < limit then return end
  local key = name .. "@" .. tostring(res)
  local e = DevTools.slow[key] or { name = name, resource = res, count = 0, max = 0 }
  e.count, e.max = e.count + 1, math.max(e.max, ms)
  DevTools.slow[key] = e
  local now = lsmp.nowMs()
  if not DevTools.warned[key] or now - DevTools.warned[key] > 60000 then
    DevTools.warned[key] = now
    lsmp.warn(("[RLX] slow hook: %s in %s took %d ms (it delays the action; limit Config.Dev.slowHookMs = %d)"):format(name, tostring(res), ms, limit))
  end
end

---------------------------------------------------------------------------
-- rlx doctor
---------------------------------------------------------------------------

local FACADES = { "rlx_ui", "rlx_identity", "rlx_skin", "rlx_inventory", "rlx_hud", "rlx_death" }

function DevTools.doctor(out)
  local problems = 0
  local function ok(text) out("  OK    " .. text) end
  local function warn(text) problems = problems + 1; out("  WARN  " .. text) end
  local function info(text) out("        " .. text) end

  out("RLX " .. Core.version .. " - doctor")

  -- Database
  if DB.ready then
    local t0 = lsmp.nowMs()
    local res = DB.run("ping", {})
    if res then ok(("database ready (%d ms)"):format(lsmp.nowMs() - t0)) else warn("database: the test query failed") end
  elseif DB.failed then
    warn("database: connection failed (rlx/server/config.lua)")
  else
    warn("database: not ready yet")
  end

  -- Bridge between resources
  local b = Core.bridge
  if b then
    if b.late > 0 then warn(("bridge: %d late answer(s): hooks do not work"):format(b.late))
    else ok(("bridge: %d resource(s) use lib/rlx.lua"):format(b.sync)) end
    if #b.old > 0 then info("old library copies: " .. table.concat(b.old, ", ")) end
  end

  -- Modules turned off
  local off = {}
  for name, on in pairs(Config.Modules or {}) do if on == false then off[#off + 1] = name end end
  table.sort(off)
  ok(#off == 0 and "modules: all on" or ("modules turned off: " .. table.concat(off, ", ")))

  -- Facade resources (the interface of the framework)
  local missing = {}
  for _, res in ipairs(FACADES) do
    local st = lsmp.getResourceState(res)
    if st ~= "started" then missing[#missing + 1] = res .. " (" .. tostring(st or "absent") .. ")" end
  end
  if #missing == 0 then ok("facade resources started") else info("facade resources not started (the core falls back): " .. table.concat(missing, ", ")) end

  -- LS:MP capabilities of rlx
  local has = lsmp.perms and lsmp.perms.hasCapability
  if type(has) == "function" then
    local man = lsmp.json.decode(lsmp.readResourceFile("manifest.json") or "") or {}
    local lacking = {}
    for cap in pairs(type(man.capabilities) == "table" and man.capabilities or {}) do
      local okc, yes = pcall(has, cap)
      if okc and not yes then lacking[#lacking + 1] = cap end
    end
    table.sort(lacking)
    if #lacking == 0 then ok("capabilities: all granted") else warn("capabilities not granted: " .. table.concat(lacking, ", ")) end
  end

  -- Player identities (needs a Token in server.cfg)
  if Characters.unverifiedSeen then warn("players are not verified by LS:MP: set a Token before opening a public server") end

  -- Hooks registered by other resources
  local hooks = {}
  for name, set in pairs(Hooks.remote) do
    for res, n in pairs(set) do hooks[#hooks + 1] = name .. " (" .. res .. (n > 1 and (" x" .. n) or "") .. ")" end
  end
  table.sort(hooks)
  ok(#hooks == 0 and "hooks: none registered by resources" or ("hooks: " .. table.concat(hooks, ", ")))
  for _, e in pairs(DevTools.slow) do
    warn(("slow hook: %s in %s, %d time(s), up to %d ms"):format(e.name, tostring(e.resource), e.count, e.max))
  end

  -- Calls to functions RLX does not have
  for res, s in pairs(DevTools.stats) do
    for fn, n in pairs(s.unknown) do warn(("%s called an unknown function %s (%d time(s)): a typo, or a newer RLX"):format(res, fn, n)) end
  end

  out(problems == 0 and "Everything looks fine." or (problems .. " point(s) to look at."))
  return problems
end

function DevTools.statsLines(out)
  local list = {}
  for res, s in pairs(DevTools.stats) do list[#list + 1] = { res = res, s = s } end
  table.sort(list, function(a, b) return a.s.calls > b.s.calls end)
  if #list == 0 then out("No call to RLX yet.") return end
  for _, e in ipairs(list) do
    local codes = {}
    for code, n in pairs(e.s.codes) do codes[#codes + 1] = code .. " x" .. n end
    table.sort(codes)
    out(("%s: %d call(s), %d failure(s), %.1f ms on average%s"):format(e.res, e.s.calls, e.s.failures,
      e.s.timed > 0 and e.s.ms / e.s.timed or 0, #codes > 0 and (" - " .. table.concat(codes, ", ")) or ""))
  end
end

function DevTools.registerCommand()
  Commands.register("rlx", {
    params = {
      { name = "action", type = "string" },
      { name = "target", type = "string", optional = true },
    },
  }, function(ctx, args)
    local action = tostring(args.action):lower()
    if action == "doctor" then
      DevTools.doctor(ctx.reply)
    elseif action == "stats" then
      DevTools.statsLines(ctx.reply)
    elseif action == "trace" then
      local target = args.target
      if target == nil or target == "off" then
        DevTools.tracing, DevTools.traceAll = {}, false
        ctx.reply("RLX trace: off")
      elseif target == "all" then
        DevTools.traceAll = true
        ctx.reply("RLX trace: every resource (rlx trace off to stop)")
      else
        DevTools.tracing[target] = not DevTools.tracing[target] or nil
        ctx.reply("RLX trace " .. target .. ": " .. (DevTools.tracing[target] and "on (rlx trace off to stop)" or "off"))
      end
    else
      ctx.reply("rlx doctor | rlx stats | rlx trace <resource|all|off>", "error")
    end
  end)
end
