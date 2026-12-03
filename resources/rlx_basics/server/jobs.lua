-- RLX Basics: job menu actions (F6), as simple examples: repair (mechanic),
-- impound (police, mechanic). The police and EMS actions are in rlx_police
-- and rlx_ambulance. Another resource can replace these: set
-- JobActions.enabled = false below and register your own with
-- RLX.RegisterJobAction (rlx README, "Job menu").

local JobActions = { enabled = true }
if not JobActions.enabled then return end

local function notify(src, text, kind) RLX.Notify(src, text, kind or "info") end

---------------------------------------------------------------------------
-- Mechanic: repair; police and mechanic: impound
---------------------------------------------------------------------------

RLX.RegisterJobAction({
  id = "repair", label = T("repair"), description = T("repair_desc"),
  job = "mechanic", target = "vehicle", distance = 4.0, order = 10,
}, function(source, netId)
  if not RLX.ProgressBar(source, { label = T("repair_progress"), duration = 8000, anim = { dict = "mini@repair", clip = "fixing_a_player" } }) then return end
  if not lsmp.entityExists(netId) then return end
  -- The game simulating the vehicle does the repair.
  local owner = lsmp.getEntityOwner(netId) or source
  lsmp.emitClient(owner, "rlx_basics:fixVehicle", netId)
  notify(source, T("repaired"), "success")
end)

RLX.RegisterJobAction({
  id = "impound", label = T("impound"), description = T("impound_desc"),
  job = { "police", "mechanic" }, target = "vehicle", distance = 4.0, order = 55,
}, function(source, netId)
  for _, pid in ipairs(lsmp.getPlayers()) do
    local ped = lsmp.getPlayerPed(pid)
    if ped and lsmp.getVehiclePedIsIn(ped) == netId then return notify(source, T("occupied"), "error") end
  end
  if not RLX.ProgressBar(source, { label = T("impounding"), duration = 5000 }) then return end
  if not lsmp.entityExists(netId) then return end
  -- A deleted owned vehicle is picked up at the impound (rlx_garage).
  local ok = lsmp.deleteEntity(netId)
  notify(source, ok and T("impounded") or T("impound_failed"), ok and "success" or "error")
end)
