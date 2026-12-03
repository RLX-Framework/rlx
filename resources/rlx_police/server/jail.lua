-- RLX Police (server): jail. The time left is kept in the character's
-- metadata ("jail"): a prisoner who reconnects goes back to their cell. A
-- prisoner who leaves the prison area is brought back.

local C = PoliceConfig
local JOB = C.job
local notify = Police.notify
local jailed = {} -- [source] = { left = seconds, reason, saveIn }
local STEP = 1      -- seconds between two checks

local function dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

local function save(src)
  local x = RLX.GetPlayer(src)
  if not x then return end
  local j = jailed[src]
  x.setMeta("jail", j and { left = j.left, reason = j.reason } or nil)
end

-- The server sees the new position a moment later: no "runaway" check
-- for the next 4 s.
local function sendInside(src)
  if jailed[src] then jailed[src].grace = 4 end
  RLX.SetPlayerCoords(src, Jail.inside, { heading = Jail.inside.heading, findGround = false })
end

local function fmt(seconds)
  seconds = math.max(0, math.floor(seconds))
  return ("%d:%02d"):format(seconds // 60, seconds % 60)
end
Police.fmtTime = fmt

-- Sends a player to jail for `minutes`.
function Police.jail(target, minutes, reason, by)
  local x = RLX.GetPlayer(target)
  minutes = math.tointeger(tonumber(minutes) and math.floor(tonumber(minutes)))
  if not x or not minutes or minutes < 1 then return false end
  minutes = math.min(minutes, C.jail.maxMinutes)
  reason = tostring(reason or "-"):sub(1, 80)
  if Police.cuffed[target] then Police.setCuffed(target, false, by) end
  Police.stopEscort(target)
  Police.takeOut(target)
  if x.isDead() then RLX.Revive(target) end
  jailed[target] = { left = minutes * 60, reason = reason, saveIn = 5, grace = 4 }
  save(target)
  sendInside(target)
  lsmp.emitClient(target, "rlx_police:jail", minutes * 60)
  notify(target, T("you_jailed", minutes, reason), "warning", 10000)
  RLX.Log("police", "Jail", ("%s -> %s, %d min (%s)"):format(by and (RLX.GetPlayer(by) or {}).name or "console", x.name, minutes, reason), "warning")
  lsmp.emit("rlx_police:jailed", target, minutes, reason, by)
  return true
end

function Police.release(src)
  if not jailed[src] then return false end
  jailed[src] = nil
  save(src)
  RLX.SetPlayerCoords(src, Jail.release, { heading = Jail.release.heading })
  lsmp.emitClient(src, "rlx_police:jail", nil)
  notify(src, T("released"), "success")
  lsmp.emit("rlx_police:released", src)
  return true
end

function Police.jailTime(src) return jailed[src] and jailed[src].left or nil end

-- Every second: the time goes down, a runaway is brought back at once. The
-- time left is written on the character every 5 s (and when they leave).
local function tick()
  for src, j in pairs(jailed) do
    if not RLX.GetPlayer(src) then
      jailed[src] = nil
    else
      j.left = j.left - STEP
      if j.left <= 0 then
        Police.release(src)
      else
        local c = RLX.GetPlayerCoords(src)
        j.grace = (j.grace or 0) - STEP
        if c and j.grace <= 0 and dist(c, Jail.inside) > Jail.radius then
          sendInside(src)
          notify(src, T("jail_back"), "error")
          lsmp.emitClient(src, "rlx_police:jail", j.left)
        end
        j.saveIn = j.saveIn - STEP
        if j.saveIn <= 0 then j.saveIn = 5; save(src) end
      end
    end
  end
end
setInterval(function() lsmp.createThread(tick) end, STEP * 1000)

-- Back in game (or this resource restarted): still time to do?
local function resume(src)
  local x = RLX.GetPlayer(src)
  local j = x and x.getMeta("jail")
  if type(j) ~= "table" or not tonumber(j.left) or j.left <= 0 then return end
  jailed[src] = { left = math.floor(j.left), reason = tostring(j.reason or "-"), saveIn = 5 }
  lsmp.wait(2500)
  if not jailed[src] then return end
  sendInside(src)
  lsmp.emitClient(src, "rlx_police:jail", jailed[src].left)
  notify(src, T("jail_left", fmt(jailed[src].left)), "warning", 8000)
end
RLX.On("playerLoaded", function(src) lsmp.createThread(function() resume(src) end) end)
lsmp.createThread(function()
  for _, p in ipairs(RLX.GetPlayers() or {}) do lsmp.createThread(function() resume(p.source) end) end
end)

-- Leaving: the exact time left goes with the character (RLX writes it just
-- after this, in the same save).
RLX.On("playerUnloading", function(src) if jailed[src] then save(src) end end)
lsmp.on("playerLeave", function(src) jailed[src] = nil end)

---------------------------------------------------------------------------
-- F6 > Send to jail, /jail and /unjail (staff)
---------------------------------------------------------------------------

RLX.RegisterJobAction({
  id = "jail", label = T("jail"), description = T("jail_desc"),
  job = { [JOB] = C.jail.minGrade }, target = "player", distance = 3.0, order = 31,
}, function(source, target)
  local t = RLX.GetPlayer(target)
  if not t then return end
  local a = RLX.Input(source, { title = T("jail") .. " : " .. t.name, fields = {
    { name = "minutes", label = T("jail_minutes"), type = "number", default = 10, min = 1, max = C.jail.maxMinutes, required = true },
    { name = "reason", label = T("jail_reason"), type = "text", required = true },
  } })
  if not a then return end
  local x = Police.officer(source)
  if not x or x.job.grade < C.jail.minGrade then return notify(source, T("jail_grade"), "error") end
  local minutes = math.floor(tonumber(a.minutes) or 0)
  if Police.jail(target, minutes, a.reason, source) then
    notify(source, T("jailed", t.name, math.min(minutes, C.jail.maxMinutes)), "success")
  end
end)

RLX.RegisterCommand("jail", {
  help = T("jail_help"), permission = "rlx.command.jail",
  params = { { name = "player", type = "player" }, { name = "minutes", type = "int" }, { name = "reason", type = "text", optional = true } },
}, function(ctx, a)
  local t = RLX.GetPlayer(a.player)
  if t and Police.jail(a.player, a.minutes, a.reason, ctx.source) then ctx.reply(T("jailed", t.name, math.min(a.minutes, C.jail.maxMinutes)), "success") end
end)

RLX.RegisterCommand("unjail", {
  help = T("unjail_help"), permission = "rlx.command.unjail",
  params = { { name = "player", type = "player" } },
}, function(ctx, a)
  local t = RLX.GetPlayer(a.player)
  if not t or not Police.release(a.player) then return ctx.reply(T("not_jailed"), "error") end
  ctx.reply(T("unjail_done", t.name), "success")
end)

lsmp.onCall("rlx_police:jail", function(caller, src, minutes, reason)
  if caller ~= nil then return nil end
  return Police.jail(math.tointeger(src), minutes, reason, nil)
end)
lsmp.onCall("rlx_police:unjail", function(caller, src)
  if caller ~= nil then return nil end
  return Police.release(math.tointeger(src))
end)
lsmp.onCall("rlx_police:jailTime", function(caller, src)
  if caller ~= nil then return nil end
  return Police.jailTime(math.tointeger(src))
end)
