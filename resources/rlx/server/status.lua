-- RLX: character statuses (hunger, thirst, stress... status module).
-- Kept in the metadata (xPlayer.getMeta("hunger") works too).
-- Every Config.Status.intervalSeconds, each status changes by "decay"; an
-- empty status (or full for an "inverse" one) costs "damage" HP.

Status = {}

local function enabled() return Modules.on("status") end

local function round(v) return math.floor(v * 100 + 0.5) / 100 end

-- Default values of missing statuses (character loaded, status added).
function Status.ensure(P)
  if not enabled() then return end
  for name, def in pairs(Registry.statuses) do
    if Util.toNumber(P.metadata[name]) == nil then P.metadata[name] = def.default end
  end
end

function Player:getStatus(name)
  local def = Registry.statuses[name]
  if not def then return nil end
  return Util.toNumber(self.metadata[name]) or def.default
end

function Player:getStatuses()
  local out = {}
  for name in pairs(Registry.statuses) do out[name] = self:getStatus(name) end
  return out
end

-- quiet: the decay over time (no hook for it, it runs for everyone).
local function setStatus(P, name, value, quiet)
  local def = Registry.statuses[name]
  if not def then return false, "unknown status: " .. tostring(name) end
  value = Util.toNumber(value)
  if not value then return false, "invalid value" end
  -- Within its bounds before the hook too: the hook sees the value that will be kept.
  value = round(math.max(def.min, math.min(def.max, value)))
  if not quiet then
    local hooked, why = Hooks.run("setStatus", { source = P.source, status = name, value = value, old = P:getStatus(name) }, { "status", "old" })
    if not hooked then return false, why or E("refused") end
    value = Util.toNumber(hooked.value) or value
  end
  value = round(math.max(def.min, math.min(def.max, value)))
  return P:setMeta(name, value)
end

function Player:setStatus(name, value) return setStatus(self, name, value, false) end

function Player:addStatus(name, amount)
  local v = self:getStatus(name)
  if v == nil then return false, "unknown status: " .. tostring(name) end
  return self:setStatus(name, v + (Util.toNumber(amount) or 0))
end

function Player:removeStatus(name, amount)
  local v = self:getStatus(name)
  if v == nil then return false, "unknown status: " .. tostring(name) end
  return self:setStatus(name, v - (Util.toNumber(amount) or 0))
end

function Status.tick()
  if not enabled() then return end
  for src, P in pairs(Players) do
    if not P:isDead() then
      local damage = 0
      for name, def in pairs(Registry.statuses) do
        local v = P:getStatus(name)
        if def.decay ~= 0 then
          setStatus(P, name, v - def.decay, true)
          v = P:getStatus(name)
        end
        local empty = (def.inverse and v >= def.max) or (not def.inverse and v <= def.min)
        if empty and def.damage > 0 then damage = damage + def.damage end
      end
      if damage > 0 then lsmp.emitClient(src, "rlx:statusDamage", damage) end
      lsmp.emit("rlx:statusTick", src)
    end
  end
end
