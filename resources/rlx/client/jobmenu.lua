-- RLX (client): job menu (F6). The list comes from the server (the actions
-- this player can do now); the client picks the target (closest player
-- or vehicle) and the server checks everything again.

if lsmp.gameType() ~= "MP" then return end

JobMenu = { busy = false }

local function serverCall(name, ...)
  local res, err = lsmp.callServer(name, ...)
  if not res then return nil, err end
  if not res.ok then return nil, res.err end
  return res.data
end

-- Runs an action of the list: picks its target, the server checks everything.
local function runAction(a)
  local target
  if a.target == "player" then
    target = Game.getClosestPlayer(a.distance)
    if not target then return Client.notify(L("nobody_near"), "error") end
  elseif a.target == "vehicle" then
    target = Game.getClosestVehicle(a.distance)
    if not target then return Client.notify(L("no_vehicle"), "error") end
  end
  -- A refusal is told by the server.
  serverCall("rlx:jobAction", a.key, target)
end

function JobMenu.open()
  if JobMenu.busy or not Client.data or Client.dead then return end
  if not Client.provider("ui") then return Client.notify(L("job_no_menu"), "error") end
  JobMenu.busy = true
  local ok, err = pcall(function()
    local data = serverCall("rlx:jobActions")
    local list = data and data.list or {}
    if #list == 0 then return Client.notify(L("job_menu_empty"), "info") end
    local items = {}
    for i, a in ipairs(list) do items[i] = { label = a.label, description = a.description, value = i } end
    local job = Client.data.job or {}
    local index = UIK.menu({ title = L("job_menu_title"), subtitle = job.label, items = items })
    local a = index and list[index]
    if not a then return end
    runAction(a)
  end)
  JobMenu.busy = false
  if not ok then lsmp.warn("[RLX] job menu: " .. tostring(err)) end
end

-- The "jobmenu" action (player settings, F6 by default).
lsmp.on("rlx:key", function(name, down)
  if name ~= "jobmenu" or not down then return end
  if not Modules.on("jobMenu") or JobMenu.busy or not Client.data then return end
  lsmp.createThread(JobMenu.open)
end)

---------------------------------------------------------------------------
-- A key for each job action, declared only for the players of its job
-- (client/keys.lua: Keys.visible): Esc > Settings > Key Bindings shows the
-- police keys to the police, the EMS keys to the EMS...
---------------------------------------------------------------------------

JobMenu.keys = {} -- key action name -> job action

local function keyName(actionKey) return "job." .. tostring(actionKey):gsub("[^%w_%-%.]", ".") end

function JobMenu.setKeys(list)
  if type(list) ~= "table" then return end
  local seen = {}
  for _, a in ipairs(list) do
    local name = keyName(a.key)
    seen[name] = true
    JobMenu.keys[name] = a
    Keys.addAction({ name = name, label = a.label, default = a.default, group = a.group or L("key_group_jobs"), job = a.jobs }, "rlx")
  end
  for name in pairs(JobMenu.keys) do
    if not seen[name] then JobMenu.keys[name] = nil; Keys.removeAction(name) end
  end
end

lsmp.onServer("rlx:jobKeys", function(list) JobMenu.setKeys(list) end)
lsmp.createThread(function()
  local list = lsmp.callServer("rlx:jobKeys")
  JobMenu.setKeys(list)
end)

lsmp.on("rlx:key", function(name, down)
  local a = down and JobMenu.keys[name]
  if not a or not Modules.on("jobMenu") or not Client.data or Client.dead or JobMenu.busy then return end
  lsmp.createThread(function()
    JobMenu.busy = true
    local ok, err = pcall(runAction, a)
    JobMenu.busy = false
    if not ok then lsmp.warn("[RLX] job key: " .. tostring(err)) end
  end)
end)

-- /jobmenu in the chat or the F8 console (even without a key).
lsmp.registerCommand("jobmenu", { help = L("help_jobmenu") }, function() lsmp.createThread(JobMenu.open) end)
Commands.registerClient("jobmenu", { help = L("help_jobmenu") }, "rlx")
lsmp.on("rlx:clientCommand:jobmenu", function() lsmp.createThread(JobMenu.open) end)
