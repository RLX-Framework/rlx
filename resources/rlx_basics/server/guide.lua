-- RLX Basics (server): an NPC to talk to, to copy. It shows, in one place:
--   RLX.AddPed                 a persistent NPC (with an LS:MP AI intent)
--   RLX.AddTarget({ ped = id })  a target option on THIS NPC only
--   RLX.OpenDialog             its name, what it says, the answers; the camera on its face
--   RLX.ShowCountdown + RLX.StartRoute   a race of checkpoints, checked by the server
--   RLX.PlayCamera             a camera flight
--   RLX.ProgressBar            with an animation and an object in the hand
--   RLX.RequestPlayer          "Accept the gift?" (Y / N)
--   RLX.AddProp({ persist })   a workbench kept across restarts, RLX.AddTarget({ prop = id })
--   RLX.AddRecipe / RLX.AddCraftingBench / RLX.OpenCrafting   crafting at that bench
--
-- /guidedemo (staff): the guide stands in front of you (kept across restarts).
-- /guidedemo off: remove it.

local ID = "rlx_guide"
local BENCH = "rlx_guide_bench"
local spot = nil

-- Items and recipes of the demo (the lockpick and the repair kit exist in RLX).
RLX.RegisterItem("scrap_metal", { label = { en = "Scrap metal", fr = "Ferraille" }, weight = 200 })
RLX.RegisterItem("tape", { label = { en = "Duct tape", fr = "Ruban adhésif" }, weight = 50 })
RLX.AddRecipe({
  id = "guide_lockpick", category = T("guide_tools"), result = { item = "lockpick", count = 1 },
  ingredients = { scrap_metal = 2, tape = 1 }, duration = 4000, maxCount = 5,
  anim = { dict = "mini@repair", clip = "fixing_a_ped", flag = 49 }, skillCheck = { "easy", "medium" },
  bench = "guide_bench",
})
RLX.AddRecipe({
  id = "guide_repairkit", category = T("guide_tools"), result = { item = "repairkit", count = 1 },
  ingredients = { scrap_metal = 4, tape = 2 }, tools = { "lockpick" }, money = { money = 25 }, duration = 6000,
  anim = { dict = "mini@repair", clip = "fixing_a_ped", flag = 49 }, bench = "guide_bench",
})

-- The workbench, 2 m to the guide's right, on the ground. persist = true: RLX
-- puts it back by itself after a restart of the server.
local function placeBench(at)
  local h = math.rad(at.heading or 0.0)
  local b = { x = at.x + math.cos(h) * 2.0, y = at.y + math.sin(h) * 2.0, z = at.z - 1.0 }
  RLX.AddProp({ id = BENCH, model = "prop_tool_bench02", coords = b, heading = at.heading or 0.0, persist = true })
  RLX.AddCraftingBench({ id = "guide_bench", label = T("guide_bench"), coords = b, radius = 2.5, point = false })
end

local function place(at)
  spot = at
  placeBench(at)
  return RLX.AddPed({
    id = ID, model = "a_m_y_business_03", coords = at, heading = at.heading or 0.0,
    behavior = "idle", scenario = "WORLD_HUMAN_STAND_IMPATIENT", invincible = true, calm = true,
    data = { name = T("guide_name") },
  })
end

lsmp.createThread(function()
  local saved = lsmp.storage.get("guidedemo")
  if type(saved) == "table" and saved.x then place(saved) end
end)

-- A race on foot: four checkpoints around the guide, a countdown, the time.
local function race(source)
  local c, r = spot, 22.0
  local points = {
    { x = c.x + r, y = c.y, z = c.z }, { x = c.x, y = c.y + r, z = c.z },
    { x = c.x - r, y = c.y, z = c.z }, { x = c.x, y = c.y - r, z = c.z },
  }
  RLX.ShowCountdown(source, { seconds = 3, text = T("guide_go") })
  lsmp.wait(3000)
  RLX.StartRoute(source, { id = "guide_race", points = points, radius = 4.0, laps = 1, timeLimit = 90, kind = "ground" }, function(src, event, info)
    if event == "point" then
      RLX.PlaySoundFor(src, "CHECKPOINT_NORMAL", "HUD_MINI_GAME_SOUNDSET")
    elseif event == "finish" then
      RLX.ShowBigMessage(src, { title = T("guide_race_done"), text = ("%.1f s"):format((info.time or 0) / 1000) })
    else
      RLX.Notify(src, T("guide_race_failed", tostring(info.reason)), "error")
    end
  end)
end

-- A camera flight: close on the guide, up above, then far away.
local function tour(source)
  local c = spot
  local head = { x = c.x, y = c.y, z = c.z + 0.6 }
  local res = RLX.PlayCamera(source, {
    points = {
      { coords = { x = c.x + 2.5, y = c.y + 2.5, z = c.z + 1.2 }, lookAt = head, fov = 40, duration = 2000 },
      { coords = { x = c.x + 6.0, y = c.y - 6.0, z = c.z + 30.0 }, lookAt = head, fov = 55, duration = 5000 },
      { coords = { x = c.x - 90.0, y = c.y - 90.0, z = c.z + 70.0 }, lookAt = head, fov = 60, duration = 6000 },
    },
    blend = 800, ease = true, skip = true,
  })
  RLX.Notify(source, res == "skipped" and T("guide_tour_skipped") or T("guide_tour_done"), "info")
end

-- Taking notes: an animation and a clipboard in the hand, seen by everyone.
local function notes(source)
  local ok = RLX.ProgressBar(source, {
    duration = 5000, label = T("guide_notes"),
    anim = { dict = "missfam4", clip = "base", flag = 49 },
    prop = { model = "p_amb_clipboard_01", bone = 36029, offset = { x = 0.16, y = 0.08, z = 0.1 }, rotation = { x = -130.0, y = -50.0, z = 0.0 } },
    disable = { move = true, combat = true }, canCancel = true,
  })
  RLX.Notify(source, ok and T("guide_notes_done") or T("guide_notes_cancelled"), ok and "success" or "error")
end

-- A request the player accepts or refuses without leaving the game, then a sound.
local function gift(source)
  local yes = RLX.RequestPlayer(source, { title = T("guide_name"), text = T("guide_gift_text"), icon = "box", timeout = 20 })
  if yes == true then
    -- Both items, or none when they do not fit.
    local ok, why = RLX.Transaction(function(tx)
      tx.addItem(source, "scrap_metal", 6)
      tx.addItem(source, "tape", 3)
    end)
    if not ok then return RLX.Notify(source, why or "?", "error") end
    RLX.PlaySoundFor(source, "PICK_UP", "HUD_FRONTEND_DEFAULT_SOUNDSET")
    RLX.Notify(source, T("guide_gift_yes"), "success")
  else
    RLX.Notify(source, yes == false and T("guide_gift_no") or T("guide_gift_late"), "info")
  end
end

local function talk(source)
  local choice = RLX.OpenDialog(source, {
    ped = ID, title = T("guide_name"), text = T("guide_hello"),
    options = {
      { label = T("guide_race"), value = "race", icon = "star" },
      { label = T("guide_tour"), value = "tour", icon = "map" },
      { label = T("guide_notes_opt"), value = "notes", icon = "box" },
      { label = T("guide_gift_opt"), value = "gift", icon = "star" },
      { label = T("guide_bye"), value = "bye", icon = "x" },
    },
  })
  if choice == "race" then race(source)
  elseif choice == "tour" then tour(source)
  elseif choice == "notes" then notes(source)
  elseif choice == "gift" then gift(source) end
end

RLX.AddTarget({ id = "guide_talk", ped = ID, label = T("guide_talk"), icon = "user", distance = 3.0 }, function(source)
  lsmp.createThread(function() talk(source) end)
end)
RLX.AddTarget({ id = "guide_craft", prop = BENCH, label = T("guide_craft"), icon = "gear", distance = 2.5 }, function(source)
  lsmp.createThread(function() RLX.OpenCrafting(source, "guide_bench") end)
end)

RLX.RegisterCommand("guidedemo", {
  help = T("guidedemo_help"), permission = "rlx.command.guidedemo", console = false,
  params = { { name = "off", type = "string", optional = true } },
}, function(ctx, a)
  if a.off == "off" then
    RLX.RemovePed(ID)
    RLX.RemoveProp(BENCH)
    RLX.RemoveCraftingBench("guide_bench")
    spot = nil
    lsmp.storage.delete("guidedemo")
    return ctx.reply(T("guidedemo_off"), "success")
  end
  local me = RLX.GetPlayerCoords(ctx.source)
  if not me then return ctx.reply(T("guidedemo_nowhere"), "error") end
  -- 1.5 m in front of you, facing you.
  local h = math.rad(me.heading or 0.0)
  local at = { x = me.x - math.sin(h) * 1.5, y = me.y + math.cos(h) * 1.5, z = me.z, heading = ((me.heading or 0.0) + 180.0) % 360.0 }
  local ok, err = place(at)
  if not ok then return ctx.reply(tostring(err), "error") end
  lsmp.storage.set("guidedemo", at)
  ctx.reply(T("guidedemo_on"), "success")
end)
