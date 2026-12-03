-- RLX: scheduled tasks at the server's real time (RLX.AddCron in lib/rlx.lua).
-- A task: id, and either `every` (minutes, counted from midnight) or a time:
-- `minute` (0 by default), `hour` (nil: every hour), `weekday` (1 = Monday ...
-- 7 = Sunday, nil: every day). The owning resource gets the local event
-- "rlx:cron:<resource>:<id>" with { year, month, day, hour, minute, weekday }.

Cron = { list = {}, lastKey = nil }

local function int(v, min, max)
  v = Util.toInt(v)
  if v == nil then return nil end
  if v < min or v > max then return false end
  return v
end

function Cron.add(def, owner)
  if type(def) ~= "table" then return nil, "definition expected" end
  local id = def.id ~= nil and tostring(def.id) or nil
  if not id or not id:match("^[%w_%-%.:]+$") then return nil, "invalid id" end
  local c = { id = id, owner = owner }
  c.every = int(def.every, 1, 1440)
  c.minute = int(def.minute, 0, 59)
  c.hour = int(def.hour, 0, 23)
  c.weekday = int(def.weekday, 1, 7)
  if c.every == false or c.minute == false or c.hour == false or c.weekday == false then return nil, "value out of range" end
  if not c.every and c.minute == nil then c.minute = 0 end
  Cron.list[owner .. ":" .. id] = c
  return id
end

function Cron.remove(id, owner)
  local key = tostring(owner) .. ":" .. tostring(id)
  if not Cron.list[key] then return false end
  Cron.list[key] = nil
  return true
end

function Cron.unregisterResource(resource)
  for key, c in pairs(Cron.list) do if c.owner == resource then Cron.list[key] = nil end end
end

local function due(c, t)
  if c.every then return (t.hour * 60 + t.min) % c.every == 0 end
  if c.minute ~= t.min then return false end
  if c.hour and c.hour ~= t.hour then return false end
  if c.weekday and c.weekday ~= t.weekday then return false end
  return true
end

-- Checked every 10 s; each minute is run once.
function Cron.tick(now)
  local d = now or os.date("*t")
  local key = ("%04d%02d%02d%02d%02d"):format(d.year, d.month, d.day, d.hour, d.min)
  if key == Cron.lastKey then return 0 end
  Cron.lastKey = key
  local t = { year = d.year, month = d.month, day = d.day, hour = d.hour, min = d.min, weekday = (d.wday + 5) % 7 + 1 }
  local info = { year = t.year, month = t.month, day = t.day, hour = t.hour, minute = t.min, weekday = t.weekday }
  local n = 0
  for _, c in pairs(Cron.list) do
    if due(c, t) then
      n = n + 1
      lsmp.emit("rlx:cron:" .. c.owner .. ":" .. c.id, info)
    end
  end
  return n
end

setInterval(function() if Modules.on("cron") then Cron.tick() end end, 10000)
