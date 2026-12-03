-- RLX (server): time played and away from keyboard.
--
-- Playtime: every character counts the minutes played (metadata "playtime",
-- seconds). xPlayer.getPlaytime() / RLX.GetPlayerPlaytime(source) -> { total, session }.
-- AFK: a player who has not moved for Config.Afk.minutes is "away"
-- (event rlx:playerAfk (source, true|false), RLX.IsPlayerAfk(source)). With
-- Config.Afk.kick, they are kicked after kickMinutes (permission
-- "rlx.afk.bypass": never).

Activity = { last = {} } -- [source] = { pos, since, afk }

local function nowS() return lsmp.nowMs() // 1000 end
local function loadedS(P) return (P.loadedAt and P.loadedAt // 1000) or nowS() end

local function cfg() return Config.Afk or {} end

function Activity.playtime(src)
  local P = Players[Util.toInt(src) or -1]
  if not P then return nil end
  local total = Util.toInt(P.metadata.playtime) or 0
  local session = math.max(0, nowS() - loadedS(P))
  return { total = total + (session - (P.playtimeCounted or 0)), session = session }
end

function Activity.isAfk(src)
  local a = Activity.last[Util.toInt(src) or -1]
  return a ~= nil and a.afk == true
end

-- Every minute: time played, and who has not moved.
setInterval(function()
  if not Modules.on("afk") then return end
  local now = nowS()
  local c = cfg()
  for src, P in pairs(Players) do
    -- Playtime: what was played since the last count goes into the metadata.
    local session = math.max(0, now - loadedS(P))
    local add = session - (P.playtimeCounted or 0)
    if add > 0 then
      P.playtimeCounted = session
      P:setMeta("playtime", (Util.toInt(P.metadata.playtime) or 0) + add)
    end
    -- AFK: the same place (2 m) for too long.
    local ped = lsmp.getPlayerPed(src)
    local pos = ped and lsmp.getEntityCoords(ped)
    if pos and c.minutes and c.minutes > 0 then
      local a = Activity.last[src]
      if not a or Util.distance(a.pos, pos) > 2.0 then
        if a and a.afk then lsmp.emit("rlx:playerAfk", src, false) end
        Activity.last[src] = { pos = { x = pos.x, y = pos.y, z = pos.z }, since = now, afk = false }
      else
        local idle = now - a.since
        if not a.afk and idle >= c.minutes * 60 then
          a.afk = true
          lsmp.emit("rlx:playerAfk", src, true)
          if c.kick and not lsmp.perms.has(src, "rlx.afk.bypass") then
            P:showNotification(L("afk_warning", math.max(1, (c.kickMinutes or 30) - c.minutes)), "warning", 15000)
          end
        end
        if a.afk and c.kick and idle >= (c.kickMinutes or 30) * 60 and not lsmp.perms.has(src, "rlx.afk.bypass") then
          lsmp.kickPlayer(src, L("afk_kicked"))
        end
      end
    end
  end
end, 60000)

-- Leaving: the last minutes count too.
lsmp.on("rlx:playerUnloading", function(src)
  local P = Players[src]
  if not P then return end
  local session = math.max(0, nowS() - loadedS(P))
  local add = session - (P.playtimeCounted or 0)
  if add > 0 then P.playtimeCounted = session; P:setMeta("playtime", (Util.toInt(P.metadata.playtime) or 0) + add) end
end)
lsmp.on("playerLeave", function(src) Activity.last[src] = nil end)
