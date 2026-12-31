-- RLX: tools for developers.
--
--   rlx doctor               a check-up of the framework, in the console
--   rlx trace <resource>     prints every call this resource makes to RLX
--   rlx trace all | off      every resource / stop tracing
--   rlx stats                calls, failures and slow hooks per resource
--   rlx profile [resource]   where RLX's time goes, per resource (server/profile.lua)
--   rlx rights [resource]    what each resource may do (server/rights.lua)
--   rlx item <number>        where an item is, and its life (server/identity.lua)
--   rlx items check          items held twice in the whole database
--   rlx locales              what each resource's translations miss, by language
--   rlx locales <code> template   a file to translate per resource (data folder)
--
-- Typed in the server console, or in the chat by a player with the
-- permission rlx.command.rlx. Slow hooks are reported on their own
-- (Config.Dev.slowHookMs): a hook runs during the action it watches.

DevTools = { stats = {}, tracing = {}, traceAll = false, slow = {}, warned = {}, locales = {}, configReports = {} }

local function cfg() return Config.Dev or {} end

-- What RLX.UseConfig laid in each resource (lib/rlx.lua, lib/rlx.js).
lsmp.on("rlx:configReport", function(res, report)
  if type(res) ~= "string" or type(report) ~= "table" then return end
  local function lines(t)
    local out = {}
    for _, l in ipairs(type(t) == "table" and t or {}) do if type(l) == "string" then out[#out + 1] = l end end
    return out
  end
  local r = { applied = lines(report.applied), refused = lines(report.refused) }
  DevTools.configReports[res] = (#r.applied > 0 or #r.refused > 0) and r or nil
end)
lsmp.on("resourceStop", function(name) DevTools.configReports[name] = nil end)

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
  if Profile then Profile.call(from, fn, ms, WAITS[fn]) end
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
  if Profile then Profile.hook(name, res, ms) end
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

  -- Saves (server/store.lua)
  local st = Store.report()
  if not st.ok then warn(("saves: the database does not take them, %d change(s) wait%s"):format(st.waiting, st.journal and " in the journal" or " in memory"))
  else ok(("saves: %d done (last: %d ms)%s"):format(st.commits, st.lastMs, st.journal and ", journal on" or ", journal OFF")) end
  if st.recovered > 0 then info(("the last stop was abrupt: %d change(s) recovered from the journal at this start"):format(st.recovered)) end
  if st.rejected > 0 then warn(("%d save(s) refused by the database, set aside in data/rlx/journal.log.refused"):format(st.rejected)) end

  -- Rights (server/rights.lua)
  local view = Rights.view()
  if not view.certified then warn("rights: this LS:MP does not let RLX check which resource is calling") end
  local silent, unproved, blocked = {}, {}, {}
  for _, r in ipairs(view.resources) do
    if not r.declared and next(Rights.used[r.name] or {}) then silent[#silent + 1] = r.name end
    if not r.known then unproved[#unproved + 1] = r.name end
    for _, x in ipairs(r.rights) do if x.why == "waiting" then blocked[#blocked + 1] = r.name .. " " .. x.name end end
  end
  ok("rights: " .. view.mode .. " mode")
  if #silent > 0 then info("change things without declaring it (RLX.DeclareRights): " .. table.concat(silent, ", ")) end
  if #unproved > 0 then info("did not prove who they are (old copy of the library?): " .. table.concat(unproved, ", ")) end
  if #blocked > 0 then warn("wait for your answer (rlx rights): " .. table.concat(blocked, ", ")) end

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
    local e = Compat.resources[res]
    local newer = e and e.needs and Util.versionOlder(Core.version, e.needs)
    for fn, n in pairs(s.unknown) do
      warn(("%s called an unknown function %s (%d time(s)): %s"):format(res, fn, n,
        newer and ("it needs RLX " .. e.needs) or "a typo, or a newer RLX"))
    end
  end

  -- Settings given through LS:MP (LSAdmin, server.cfg, resources.json)
  local oc = OpConfig and OpConfig.report() or { applied = {}, refused = {} }
  if #oc.applied > 0 then ok("settings from LS:MP: " .. table.concat(oc.applied, ", ")) end
  for _, line in ipairs(oc.refused) do warn("setting from LS:MP refused: " .. line) end
  -- The same for the resources that use RLX.UseConfig.
  local names = {}
  for res in pairs(DevTools.configReports) do names[#names + 1] = res end
  table.sort(names)
  for _, res in ipairs(names) do
    local r = DevTools.configReports[res]
    if #r.applied > 0 then ok(res .. ": settings from LS:MP: " .. table.concat(r.applied, ", ")) end
    for _, line in ipairs(r.refused) do warn(res .. ": setting from LS:MP refused: " .. line) end
  end

  -- Living objects whose model never shows in the players' games
  for _, b in pairs(Objects and Objects.badModels or {}) do
    warn(("object kind %s: its model %s does not show in the players' games: pick another model"):format(b.type, tostring(b.model)))
  end

  -- Versions: resources that need a newer RLX, old names still in use (rlx compat)
  local compat = Compat.problems()
  if #compat == 0 then ok("compatibility: every resource runs on this RLX") end
  for _, line in ipairs(compat) do warn(line) end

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

---------------------------------------------------------------------------
-- rlx locales: the translations of every resource (each lib reports its own)
---------------------------------------------------------------------------

-- The framework's own report, like the libs send theirs.
local function coreReport()
  local report = { texts = 0, languages = {}, labels = { total = 0, missing = {} }, english = {}, translations = {} }
  for k, v in pairs(Locales.en or {}) do report.texts = report.texts + 1; report.english[k] = v end
  for _, l in ipairs(I18n.available()) do
    if l.code ~= "en" then
      local c = I18n.compare(Locales, l.code)
      report.languages[l.code] = { missing = c.missing, values = c.values }
      report.translations[l.code] = Util.deepCopy(Locales[l.code] or {})
      local miss = {}
      for en, v in pairs(I18n.seen) do
        local dict = type(Labels) == "table" and Labels[l.code]
        if type(v[l.code]) ~= "string" and not (type(dict) == "table" and dict[en]) then miss[#miss + 1] = en end
      end
      table.sort(miss)
      report.labels.missing[l.code] = miss
    end
  end
  report.labels.names, report.labels.translations = {}, {}
  for en, v in pairs(I18n.seen) do
    report.labels.total = report.labels.total + 1
    report.labels.names[#report.labels.names + 1] = en
    for code, text in pairs(v) do
      if code ~= "en" and type(text) == "string" then
        report.labels.translations[code] = report.labels.translations[code] or {}
        report.labels.translations[code][en] = text
      end
    end
  end
  for code, dict in pairs(type(Labels) == "table" and Labels or {}) do
    report.labels.translations[code] = report.labels.translations[code] or {}
    for en, text in pairs(dict) do if I18n.seen[en] then report.labels.translations[code][en] = text end end
  end
  table.sort(report.labels.names)
  return report
end

function DevTools.localeReports()
  local all = { rlx = coreReport() }
  for res, r in pairs(DevTools.locales) do all[res] = r end
  local names = {}
  for res in pairs(all) do names[#names + 1] = res end
  table.sort(names)
  return all, names
end

function DevTools.localeLines(out, only)
  local all, names = DevTools.localeReports()
  local langs = {}
  for _, l in ipairs(I18n.available()) do if l.code ~= "en" then langs[#langs + 1] = l.code end end
  if only then langs = { only } end
  out(("RLX translations (%s): texts missing / names missing, per language"):format(table.concat(langs, ", ")))
  local total = {}
  for _, res in ipairs(names) do
    local r, cells = all[res], {}
    for _, code in ipairs(langs) do
      local l = r.languages[code] or { missing = {}, values = {} }
      local ml = r.labels.missing[code] or {}
      total[code] = (total[code] or 0) + #l.missing + #ml
      local cell = (#l.missing == 0 and #ml == 0) and "ok" or (#l.missing .. "/" .. #ml)
      if #l.values > 0 then cell = cell .. (" (%d with other values)"):format(#l.values) end
      cells[#cells + 1] = code .. " " .. cell
    end
    out(("  %-16s %4d texts  %s"):format(res, r.texts, table.concat(cells, "  ")))
  end
  local sums = {}
  for _, code in ipairs(langs) do sums[#sums + 1] = code .. " " .. (total[code] == 0 and "complete" or (total[code] .. " to translate")) end
  out("  " .. table.concat(sums, " | "))
  if only and total[only] and total[only] > 0 then out("  rlx locales " .. only .. " template: a file to translate per resource") end
end

-- One file per resource, ready to translate: what exists, and the English texts
-- still to translate (marked). In the data folder of rlx: locales/<code>/<resource>.lua.
function DevTools.localeTemplate(code, out)
  if type(code) ~= "string" or not code:match("^%l%l$") then return out("rlx locales <code> template: a two-letter language code (es, de, it...)", "error") end
  local all, names = DevTools.localeReports()
  local dir = lsmp.getDataPath() .. "/locales/" .. code
  pcall(lsmp.fs.mkdir, lsmp.getDataPath() .. "/locales")
  pcall(lsmp.fs.mkdir, dir)
  local written = 0
  for _, res in ipairs(names) do
    local r = all[res]
    local tr = r.translations and r.translations[code] or {}
    local keys = {}
    for k in pairs(r.english or {}) do keys[#keys + 1] = k end
    table.sort(keys)
    local lines = {
      ("-- %s: texts in %s. Translate the lines marked TODO, then copy this file as"):format(res, I18n.names[code] or code),
      ("-- resources/%s/locales/%s.lua. Keep the keys and the {1}, {2}... values."):format(res, code),
      "", "Locales = Locales or {}", "", ("Locales.%s = {"):format(code),
    }
    local todo = 0
    for _, k in ipairs(keys) do
      local v = tr[k]
      if v == nil then todo = todo + 1 end
      lines[#lines + 1] = ("  [%q] = %q,%s"):format(k, tostring(v or r.english[k]), v == nil and " -- TODO" or "")
    end
    lines[#lines + 1] = "}"
    local names = r.labels.names or {}
    if #names > 0 then
      local have = (r.labels.translations or {})[code] or {}
      lines[#lines + 1] = ""
      lines[#lines + 1] = "-- The names of the configs, by their English name."
      lines[#lines + 1] = "Labels = Labels or {}"
      lines[#lines + 1] = ("Labels.%s = {"):format(code)
      for _, en in ipairs(names) do
        local v = have[en]
        if v == nil then todo = todo + 1 end
        lines[#lines + 1] = ("  [%q] = %q,%s"):format(en, v or en, v == nil and " -- TODO" or "")
      end
      lines[#lines + 1] = "}"
    end
    if todo > 0 or next(tr) == nil then
      local ok = lsmp.fs.writeFile(dir .. "/" .. res .. ".lua", table.concat(lines, "\n") .. "\n")
      if ok then written = written + 1 end
    end
  end
  out(("RLX: %d file(s) to translate in %s"):format(written, dir))
end

-- rlx item <number>: where it is, and its life.
function DevTools.itemLines(out, uid)
  if not uid then return out("rlx item <number> (item.uid)", "error") end
  local where, why = Identity.find(uid)
  if why then return out(why, "error") end
  local list = Identity.history(uid, 30) or {}
  if where then out(("RLX item %s: held by %s%s"):format(uid, where.holder, where.name and " (" .. where.name .. ")" or ""))
  else out("RLX item " .. uid .. (#list > 0 and ": nobody holds it any more" or ": unknown")) end
  for _, h in ipairs(list) do
    out(("  %s  %-8s %s  %s -> %s  (%s)"):format(os.date("%Y-%m-%d %H:%M:%S", (h.time or 0) // 1000), h.action, h.item, h.from or "-", h.to or "-", h.resource))
  end
end

-- rlx items check: numbers and serials held twice in the whole database.
function DevTools.checkItems(out)
  local r, err = Identity.check()
  if not r then return out(err, "error") end
  out(("RLX items: %d stacks read, %s"):format(r.stacks, #r.copies == 0 and "no copy" or #r.copies .. " number(s) held twice"))
  for _, c in ipairs(r.copies) do out(("  %s %s (%s): %s"):format(c.what, c.value, c.item, table.concat(c.holders, ", "))) end
end

function DevTools.registerCommand()
  Commands.register("rlx", {
    params = {
      { name = "action", type = "string" },
      { name = "target", type = "string", optional = true },
      { name = "more", type = "string", optional = true },
      { name = "last", type = "string", optional = true },
    },
  }, function(ctx, args)
    local action = tostring(args.action):lower()
    if action == "doctor" then
      DevTools.doctor(ctx.reply)
    elseif action == "compat" then
      Compat.lines(ctx.reply)
    elseif action == "stats" then
      DevTools.statsLines(ctx.reply)
    elseif action == "rights" then
      Rights.command(ctx.reply, args.target, args.more, args.last)
    elseif action == "item" then
      DevTools.itemLines(ctx.reply, args.target and tostring(args.target):lower())
    elseif action == "items" then
      DevTools.checkItems(ctx.reply)
    elseif action == "profile" then
      if args.target and tostring(args.target):lower() == "reset" then
        Profile.reset()
        ctx.reply("RLX profile: started again")
      else
        Profile.lines(ctx.reply, args.target and tostring(args.target) or nil)
      end
    elseif action == "locales" then
      local code = args.target and tostring(args.target):lower() or nil
      if args.more and tostring(args.more):lower() == "template" then DevTools.localeTemplate(code, ctx.reply)
      else DevTools.localeLines(ctx.reply, code) end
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
      ctx.reply("rlx doctor | rlx compat | rlx stats | rlx profile [resource|reset] | rlx trace <resource|all|off> | rlx locales [code] [template] | rlx rights [resource] | rlx item <number> | rlx items check", "error")
    end
  end)
end
