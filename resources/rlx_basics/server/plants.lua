-- RLX Basics (server): a hemp plant, to copy. It shows RLX living objects in one place:
--   RLX.DefineObject     a kind of object: its model, its state, its interactions
--   stages               another model while the state matches (it grows)
--   every                the plant grows and drinks over time, here, even with nobody around
--   when                 an interaction only while the state allows it
--   item + consume       the interaction needs an item and uses it
--   ownerOnly            only the one who planted it harvests it
--   RLX.SpawnObject      from a usable item: the seed is planted in front of the player
--
-- Give yourself seeds and water (/giveitem <your id> hemp_seed 2, /giveitem <your id> water 2),
-- use a seed in the inventory, water the plant, watch it grow, harvest it.

RLX.RegisterItem("hemp_seed", { label = { en = "Hemp seed", fr = "Graine de chanvre" }, weight = 5, usable = true })
RLX.RegisterItem("hemp", { label = { en = "Hemp", fr = "Chanvre" }, weight = 50 })

RLX.DefineObject("hemp_plant", {
  label = T("plant_label"),
  model = "bkr_prop_weed_01_small_01a",                                       -- just planted
  stages = {
    { when = { growth = { min = 100 } }, model = "bkr_prop_weed_lrg_01a" },  -- ripe
    { when = { growth = { min = 40 } }, model = "bkr_prop_weed_med_01a" },   -- growing
  },
  noOffset = true,                                                            -- these models sit on their origin
  state = { growth = 0, water = 30 },
  maxPerOwner = 6,
  every = {
    seconds = 20,
    -- Runs here, for every plant of the server: it grows while it has water.
    run = function(obj)
      local s = obj.state
      if s.growth >= 100 or s.water <= 0 then return end
      obj:set({ growth = math.min(100, s.growth + 10), water = math.max(0, s.water - 10) })
    end,
  },
  interactions = {
    { id = "water", label = T("plant_water"), icon = "droplet", item = "water", consume = true,
      when = { water = { max = 70 }, growth = { max = 99 } },
      run = function(obj) obj.state.water = 100 end },
    { id = "harvest", label = T("plant_harvest"), icon = "hand", when = { growth = { min = 100 } }, ownerOnly = true,
      run = function(obj, xPlayer)
        -- No room: the plant stays. The plant cannot go: the harvest is taken back.
        local ok, why = xPlayer.addItem("hemp", 4)
        if not ok then return xPlayer.showNotification(why or "?", "error") end
        local gone, err = obj:remove(xPlayer.source)
        if not gone then
          xPlayer.removeItem("hemp", 4)
          xPlayer.showNotification(err or "?", "error")
        end
      end },
    { id = "dig", label = T("plant_dig"), icon = "trash", when = { growth = { max = 99 } }, ownerOnly = true,
      run = function(obj, xPlayer) obj:remove(xPlayer.source) end },
  },
})

-- Using a seed plants it on the ground, a metre in front of the player.
RLX.RegisterUsableItem("hemp_seed", function(source)
  local x = RLX.GetPlayer(source)
  local c = RLX.GetPlayerCoords(source)
  if not x or not c then return end
  local h = math.rad(c.heading or 0.0)
  local spot = { x = c.x - math.sin(h) * 1.2, y = c.y + math.cos(h) * 1.2, z = c.z - 0.98 }
  -- The seed first: no plant without it. It comes back if the plant is refused (too many plants...).
  local taken, why = x.removeItem("hemp_seed", 1)
  if not taken then return x.showNotification(why or "?", "error") end
  local id, err = RLX.SpawnObject("hemp_plant", spot, { owner = x.citizenid, heading = c.heading, dimension = lsmp.getPlayerDimension(source) })
  if not id then
    x.addItem("hemp_seed", 1)
    return x.showNotification(tostring(err), "error")
  end
end)
