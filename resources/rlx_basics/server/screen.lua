-- RLX Basics (server): example of a live screen in the world, to copy.
-- RLX.AddScreen shows web/screen.html of THIS resource on a wall, for every
-- player; RLX.EmitScreen sends it data; RLX.AddCron refreshes it each minute.
--
-- /screendemo (staff): put it on the wall you are looking at.
-- /screendemo off: remove it. Its place is kept across restarts.

local ID = "rlx_demo"

local function info()
  local c = RLX.GetClock() or {}
  RLX.EmitScreen(ID, "info", {
    players = #(RLX.GetPlayers() or {}),
    time = c.hours and ("%02d:%02d"):format(c.hours, c.minutes or 0) or "--:--",
    version = (RLX.GetVersion() or {}).framework or "?",
  })
end

local function place(spot)
  local ok, err = RLX.AddScreen({
    id = ID, page = "screen.html",
    position = spot.position, direction = spot.direction,
    width = 3.2, height = 1.8, depth = 1.2,
    resolution = { 1280, 720 }, fps = 15, distance = 45,
  })
  if ok then info() end
  return ok, err
end

-- Back at its place when the resource starts.
lsmp.createThread(function()
  local saved = lsmp.storage.get("screendemo")
  if type(saved) == "table" then place(saved) end
end)

RLX.AddCron({ id = "screendemo", every = 1 }, function() info() end)

-- Announcements (/announce) show on the screen too.
lsmp.on("chat:broadcast", function(text) RLX.EmitScreen(ID, "announce", tostring(text or "")) end)

RLX.RegisterCommand("screendemo", {
  help = T("screendemo_help"), permission = "rlx.command.screendemo", console = false,
  params = { { name = "off", type = "string", optional = true } },
}, function(ctx, a)
  if a.off == "off" then
    RLX.RemoveScreen(ID)
    lsmp.storage.delete("screendemo")
    return ctx.reply(T("screendemo_off"), "success")
  end
  -- The player's game finds the wall they look at.
  local spot = lsmp.callClient(ctx.source, "rlx_basics:wallSpot")
  if type(spot) ~= "table" or not spot.position then return ctx.reply(T("screendemo_nowall"), "error") end
  local ok, err = place(spot)
  if not ok then return ctx.reply(tostring(err), "error") end
  lsmp.storage.set("screendemo", spot)
  ctx.reply(T("screendemo_on"), "success")
end)
