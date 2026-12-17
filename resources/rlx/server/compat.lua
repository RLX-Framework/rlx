-- RLX: versions and compatibility.
--
-- Each resource can say which RLX it needs: RLX.Require("0.32.0") at the top
-- of a script. A server that runs an older RLX says so clearly at start, in
-- `rlx doctor` and in `rlx compat`. (Not in manifest.json: LS:MP warns about
-- keys it does not know.)
--
-- A function that is renamed keeps working under its old name. Each resource
-- that still uses an old name is told once, with the new name.

Compat = { resources = {}, old = {} }

-- Old names still answered: the new name, and the version that renamed it.
Compat.RENAMED = {
  setCoords = { use = "setPlayerCoords", since = "0.28.0" },
  setInvincible = { use = "setPlayerInvincible", since = "0.28.0" },
  pedPlayAnim = { use = "playPedAnim", since = "0.28.0" },
  screenEmit = { use = "emitScreen", since = "0.28.0" },
  isAfk = { use = "isPlayerAfk", since = "0.28.0" },
  getPlaytime = { use = "getPlayerPlaytime", since = "0.28.0" },
}

-- "0.32", ">=0.32.0", "^0.32.0", "v0.32.0" -> "0.32.0"; nil when there is no number.
function Compat.normalize(v)
  if type(v) == "number" then v = tostring(v) end
  if type(v) ~= "string" then return nil end
  local parts = {}
  for n in v:gmatch("%d+") do parts[#parts + 1] = n end
  if #parts == 0 then return nil end
  while #parts < 3 do parts[#parts + 1] = "0" end
  return table.concat(parts, ".", 1, 3)
end

local function entry(res)
  local e = Compat.resources[res]
  if not e then
    e = { name = res }
    Compat.resources[res] = e
  end
  return e
end

-- A resource says which RLX it needs (RLX.Require) or the version of its library.
-- Returns true when this server runs that version or a later one, and the
-- version it runs.
function Compat.declare(res, info)
  res = tostring(res or "?")
  info = type(info) == "table" and info or {}
  local e = entry(res)
  if info.lib ~= nil then e.lib = tostring(info.lib) end
  local needs = Compat.normalize(info.needs)
  if info.needs ~= nil and not needs then
    lsmp.warn(("[RLX] %s: \"%s\" is not a version (expected something like \"0.32.0\")"):format(res, tostring(info.needs)))
  end
  if needs and (not e.needs or Util.versionOlder(e.needs, needs)) then
    e.needs = needs
  end
  -- The answer is about the version asked now; the highest one asked is kept.
  local fine = not needs or not Util.versionOlder(Core.version, needs)
  if not fine and e.told ~= e.needs then
    e.told = e.needs
    lsmp.warn(("[RLX] %s needs RLX %s or later; this server runs %s. Update RLX: some features of %s will not work.")
      :format(res, e.needs, Core.version, res))
  end
  return fine, Core.version
end

-- A call under an old name: counted, and said once per resource and name.
function Compat.usedOld(res, old)
  res = tostring(res or "?")
  local r = Compat.RENAMED[old]
  if not r then return old end
  local set = Compat.old[res] or {}
  Compat.old[res] = set
  if not set[old] then
    lsmp.warn(("[RLX] %s calls %s, an old name: it still works, but use %s (renamed in %s)."):format(res, old, r.use, r.since))
  end
  set[old] = (set[old] or 0) + 1
  return r.use
end

-- Does RLX have this function (on this side)? "CreateReport" or "createReport".
function Compat.has(fns, name)
  if type(name) ~= "string" or name == "" then return false end
  local n = name:sub(1, 1):lower() .. name:sub(2)
  return fns[n] ~= nil or Compat.RENAMED[n] ~= nil
end

-- What `rlx doctor` reports: resources that need a newer RLX, old names in use.
function Compat.problems()
  local out = {}
  local names = {}
  for res in pairs(Compat.resources) do names[#names + 1] = res end
  table.sort(names)
  for _, res in ipairs(names) do
    local e = Compat.resources[res]
    if e.needs and Util.versionOlder(Core.version, e.needs) then
      out[#out + 1] = ("%s needs RLX %s or later (this server runs %s)"):format(res, e.needs, Core.version)
    end
  end
  names = {}
  for res in pairs(Compat.old) do names[#names + 1] = res end
  table.sort(names)
  for _, res in ipairs(names) do
    local list = {}
    for old in pairs(Compat.old[res]) do list[#list + 1] = old .. " -> " .. Compat.RENAMED[old].use end
    table.sort(list)
    out[#out + 1] = ("%s uses old names: %s"):format(res, table.concat(list, ", "))
  end
  return out
end

-- `rlx compat`: every resource connected to RLX, what it needs and what it uses.
function Compat.lines(out)
  local seen = {}
  for res in pairs(Compat.resources) do seen[res] = true end
  for res in pairs(Compat.old) do seen[res] = true end
  for res in pairs(DevTools.stats or {}) do seen[res] = true end
  seen[lsmp.getResourceName()] = nil
  local names = {}
  for res in pairs(seen) do names[#names + 1] = res end
  table.sort(names)
  out("RLX " .. Core.version .. " - compatibility")
  if #names == 0 then out("No resource uses RLX yet.") return end
  for _, res in ipairs(names) do
    local e = Compat.resources[res] or {}
    local notes = {}
    if e.needs then
      if Util.versionOlder(Core.version, e.needs) then notes[#notes + 1] = "NEEDS RLX " .. e.needs
      else notes[#notes + 1] = "needs " .. e.needs .. ": ok" end
    else
      notes[#notes + 1] = "no version declared"
    end
    if e.lib and Util.versionOlder(e.lib, Core.version) then notes[#notes + 1] = "old copy of lib/rlx.lua (" .. e.lib .. ")" end
    local old = {}
    for name in pairs(Compat.old[res] or {}) do old[#old + 1] = name .. " -> " .. Compat.RENAMED[name].use end
    table.sort(old)
    if #old > 0 then notes[#notes + 1] = "old names: " .. table.concat(old, ", ") end
    local s = DevTools.stats and DevTools.stats[res]
    local unknown = {}
    for fn in pairs(s and s.unknown or {}) do unknown[#unknown + 1] = fn end
    table.sort(unknown)
    if #unknown > 0 then notes[#notes + 1] = "unknown functions: " .. table.concat(unknown, ", ") end
    out(("  %-22s %s"):format(res, table.concat(notes, " | ")))
  end
end

-- A resource stops: what it declared goes with it (it says it again when it starts).
function Compat.unregisterResource(res)
  Compat.resources[res] = nil
  Compat.old[res] = nil
end
