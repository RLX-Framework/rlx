-- RLX Properties (client): the points inside a home (the door, and the
-- storage and wardrobe when the interior places them), for this player only.

local T = RLX.Translator(Locales)

local function clear()
  RLX.RemovePoint("prop_door")
  RLX.RemovePoint("prop_stash")
  RLX.RemovePoint("prop_wardrobe")
end

local function inside(info)
  clear()
  if type(info) ~= "table" or type(info.spawn) ~= "table" then return end
  RLX.AddPoint({ id = "prop_door", coords = info.spawn, radius = 1.3, text = T("door_inside") }, function(action)
    if action == "press" then lsmp.emitServer("rlx_properties:door") end
  end)
  if type(info.stash) == "table" and (info.access or false) then
    RLX.AddPoint({ id = "prop_stash", coords = info.stash, radius = 1.3, text = "[E] " .. T("stash") }, function(action)
      if action == "press" then lsmp.emitServer("rlx_properties:stash") end
    end)
  end
  if type(info.wardrobe) == "table" and info.access then
    RLX.AddPoint({ id = "prop_wardrobe", coords = info.wardrobe, radius = 1.3, text = "[E] " .. T("wardrobe") }, function(action)
      if action == "press" then lsmp.emitServer("rlx_properties:wardrobe") end
    end)
  end
end

lsmp.on("rlx:propertyEntered", inside)
lsmp.on("rlx:propertyExited", clear)
lsmp.on("rlx:playerLogout", clear)

-- This resource restarted while the player is inside.
lsmp.createThread(function()
  lsmp.wait(1000)
  local info = RLX.GetCurrentProperty()
  if info then inside(info) end
end)
