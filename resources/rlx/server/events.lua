-- RLX: the events rlx says to everybody and listens to itself.
--
-- A local event can be emitted by any resource, under any name. When rlx acts on
-- one of its own ("rlx:licenseAdded" gives a card, "rlx:vehicleOwnerChanged" gives the
-- keys...), it must be sure that rlx said it: these events also travel under a
-- private name, drawn at random at each start, and rlx listens to that one only.
-- Nothing changes for the other resources (RLX.On).
--
-- Loaded first: the rest of the server uses lsmp.on and lsmp.emit as usual.

local OWN = {
  ["rlx:characterCreated"] = true, ["rlx:characterDeleted"] = true, ["rlx:inventoryCleared"] = true, ["rlx:itemAdded"] = true,
  ["rlx:itemGiven"] = true, ["rlx:itemRemoved"] = true, ["rlx:licenseAdded"] = true, ["rlx:licenseRemoved"] = true,
  ["rlx:moneyChanged"] = true, ["rlx:offlineMoneyChanged"] = true, ["rlx:societyMoneyChanged"] = true, ["rlx:playerDied"] = true,
  ["rlx:playerLoaded"] = true, ["rlx:playerLogout"] = true, ["rlx:playerRespawned"] = true, ["rlx:playerUnloading"] = true,
  ["rlx:registryChanged"] = true, ["rlx:societyRegistered"] = true, ["rlx:stashChanged"] = true, ["rlx:vehicleAdded"] = true,
  ["rlx:vehicleOwnerChanged"] = true, ["rlx:vehicleRemoved"] = true, ["rlx:vehicleSpawned"] = true, ["rlx:jobChanged"] = true,
  ["rlx:gangChanged"] = true, ["rlx:dutyChanged"] = true, ["rlx:weaponsCleared"] = true,
}

local function own(name)
  return type(name) == "string" and (OWN[name] or name:sub(1, 11) == "rlx:target:" or name:sub(1, 14) == "rlx:point:rlx:")
end

local on, emit = lsmp.on, lsmp.emit
local private = "rlx:in:" .. (lsmp.randomBytes(16):gsub(".", function(c) return ("%02x"):format(c:byte()) end)) .. ":"

lsmp.on = function(name, ...)
  if own(name) then return on(private .. name, ...) end
  return on(name, ...)
end
lsmp.emit = function(name, ...)
  if own(name) then emit(private .. name, ...) end
  return emit(name, ...)
end
