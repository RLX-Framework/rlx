-- RLX: extending the player from other resources.
--
--   RLX.AddPlayerMethod("getPhoneNumber", function(xPlayer) return ... end)
--     -> xPlayer.getPhoneNumber() works everywhere, in every resource.
--   RLX.OverridePlayerMethod("addItem", function(xPlayer, name, count, md) ... end)
--     -> replaces the framework method, for everyone (the framework
--        itself calls it too: /giveitem, starting items, gifts...).
--        The original is still reachable: xPlayer.callOriginal("addItem", ...).
--   xPlayer.set("key", value) / xPlayer.get("key"): free session values
--     (lost on disconnection; to keep them, setMeta).
--
-- A method of another resource is called through the local event
-- "rlx:method:<name>" (id, source, args); it answers with "rlx:methodResult"
-- (id, { ok, res } | { ok = false, err }). lib/rlx.lua handles it.

Extend = { methods = {}, originals = {}, results = {}, nextId = 0 }

-- Methods no resource can replace.
local LOCKED = {
  sync = true, markDirty = true, updatePublicMeta = true, clearPublicMeta = true, inventoryChanged = true,
  rawInventory = true, new = true, save = true, flush = true, toClient = true, summary = true,
  callOriginal = true, set = true, get = true, getSource = true, getCitizenId = true, getIdentifier = true,
  getCharId = true, getLsmpId = true,
}

-- from: who answers, nil for an old copy of lib/rlx.lua (the event below).
function Extend.answer(from, id, reply)
  local slot = Extend.results[id]
  if not slot or type(reply) ~= "table" then return end
  local m = Extend.methods[slot.name]
  if not m then return end
  -- Only the resource that brought this method answers for it.
  if from == nil then
    if Rights.known[m.resource] then return end
  elseif from ~= m.resource or (Rights.known[from] and not Rights.isSure()) then return end
  slot.done = true
  if reply.ok then slot.res = reply.res else slot.err = tostring(reply.err or "error") end
end
lsmp.on("rlx:methodResult", function(id, reply) Extend.answer(nil, id, reply) end)

local function remoteCall(name, src, ...)
  Extend.nextId = Extend.nextId + 1
  local id = Extend.nextId
  local slot = { name = name }
  Extend.results[id] = slot
  local ok, err = pcall(lsmp.emit, "rlx:method:" .. name, id, src, Util.pack(...))
  if not ok then
    Extend.results[id] = nil
    return nil, "method failed: " .. name .. ": " .. tostring(err)
  end
  -- The method waited (database...): wait for it if we can.
  if not slot.done and coroutine.isyieldable() then
    local waited = 0
    while not slot.done and waited < 30000 do
      lsmp.wait(waited < 50 and 0 or 20)
      waited = waited + (waited < 50 and 1 or 20)
    end
  end
  Extend.results[id] = nil
  if not slot.done then return nil, "method no answer: " .. name .. " from " .. tostring(Extend.methods[name] and Extend.methods[name].resource) end
  if slot.err then return nil, slot.err end
  return Util.unpack(slot.res)
end

function Extend.register(name, resource, override)
  if type(name) ~= "string" or not name:match("^[%a_][%w_]*$") then return false, "invalid method name" end
  if LOCKED[name] then return false, "method locked: " .. name .. " cannot be overridden" end
  local current = Extend.methods[name]
  if current and current.resource ~= resource then
    return false, "method taken: " .. name .. " already belongs to " .. current.resource
  end
  local existing = rawget(Player, name)
  if override then
    if type(existing) ~= "function" then return false, "unknown method: " .. name .. " (use AddPlayerMethod)" end
    if not Extend.originals[name] and not current then Extend.originals[name] = existing end
  elseif existing ~= nil and not current then
    return false, "method exists: " .. name .. " (use OverridePlayerMethod)"
  end
  Extend.methods[name] = { resource = resource, override = override == true }
  Player[name] = function(self, ...) return remoteCall(name, self.source, ...) end
  lsmp.log(("[RLX] %s %s the method xPlayer.%s"):format(resource, override and "overrides" or "adds", name))
  lsmp.emit("rlx:playerMethodRegistered", name, resource, override == true)
  return true
end

-- A resource stops: its methods go, the originals come back.
function Extend.unregisterResource(resource)
  for name, m in pairs(Extend.methods) do
    if m.resource == resource then
      Player[name] = Extend.originals[name]
      Extend.originals[name] = nil
      Extend.methods[name] = nil
    end
  end
end

-- The framework version of a replaced method (or the method itself).
function Player:callOriginal(name, ...)
  local f = Extend.originals[name] or (not Extend.methods[name] and rawget(Player, name)) or nil
  if type(f) ~= "function" or LOCKED[name] then
    return nil, "no original method: " .. tostring(name)
  end
  return f(self, ...)
end

-- Session values: free, copied, lost on disconnection.
function Player:set(key, value)
  if type(key) ~= "string" or key == "" then return false, "invalid key" end
  if value == lsmp.null then value = nil end
  self.vars = self.vars or {}
  self.vars[key] = Util.deepCopy(value)
  lsmp.emit("rlx:playerVarChanged", self.source, key, value)
  return true
end

function Player:get(key)
  if not self.vars then return nil end
  if key == nil then return Util.deepCopy(self.vars) end
  return Util.deepCopy(self.vars[key])
end
