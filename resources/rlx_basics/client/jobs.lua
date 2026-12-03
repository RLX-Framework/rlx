-- RLX Basics (client): effects of the job menu actions (server/jobs.lua).

if lsmp.gameType() ~= "MP" then return end

-- Game natives by name, looked up once (missing in a build: false).
local nativeLookup = {}
local function native(name, ...)
  local ok, f = true, nativeLookup[name]
  if f == nil then
    local okL, g = pcall(function() return _ENV[name] end)
    f = okL and type(g) == "function" and g or false
    nativeLookup[name] = f
  end
  if ok and type(f) == "function" then return pcall(f, ...) end
  return false
end

lsmp.onServer("rlx_basics:fixVehicle", function(netId)
  local veh = lsmp.getEntityFromNetId(netId)
  if not veh or veh == 0 then return end
  setVehicleFixed(veh)
  setVehicleEngineHealth(veh, 1000.0)
  native("setVehicleBodyHealth", veh, 1000.0)
  native("setVehicleDirtLevel", veh, 0.0)
end)
