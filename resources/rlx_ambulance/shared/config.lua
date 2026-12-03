-- RLX Ambulance: settings (texts: locales/).
--
-- F6 (on duty): revive, treat a light or serious injury, diagnose, put in /
-- take out of a vehicle. Calls arrive in F6 > Calls (rlx_dispatch).
-- An unconscious player presses H (the "distress" action) to call the EMS.
-- The boss menu and the company stash are in rlx_society.
--
-- Other resources (server):
--   lsmp.call("rlx_ambulance:onDuty") -> number of paramedics on duty
-- Events (server): rlx_ambulance:revived (medic, patient), rlx_ambulance:distress (source, alertId)

AmbulanceConfig = {
  job = "ambulance",

  -- Seconds before an unconscious player may respawn at the hospital while at
  -- least one paramedic is on duty (time for them to come). nil: the core's
  -- Config.Death.respawnSeconds in every case.
  respawnWithEms = 300,

  -- Distress call of an unconscious player (the "distress" action, H).
  distress = { enabled = true, cooldown = 60, sprite = 153, color = 1 },

  -- Items used by the F6 actions (nil: none needed). Revive gives a reward.
  reviveItem = "medikit",
  smallHealItem = "bandage", smallHeal = 40,   -- health points given back (max 100)
  bigHealItem = "medikit",
  reviveReward = 150, rewardAccount = "bank",

  -- Hospital reception: anyone can pay to be treated, only when this many
  -- paramedics or fewer are on duty (0: only when nobody is).
  checkIn = { enabled = true, price = 500, maxOnDuty = 0, duration = 8000, society = true },

  -- Free items at the pharmacy (on duty), at most `max` in the inventory.
  pharmacy = { { item = "medikit", max = 10 }, { item = "bandage", max = 20 } },

  -- Job vehicles (min grade). The plate starts with `platePrefix`.
  vehicles = {
    { model = "ambulance", label = "Ambulance", grade = 0 },
    { model = "lguard", label = { en = "Lifeguard SUV", fr = "4x4 de secours" }, grade = 1 },
  },
  platePrefix = "EMS",

  -- Uniforms: components { [component] = { drawable, texture } } and props
  -- { [anchor] = { drawable, texture } } (-1 = none), per sex.
  outfits = {
    m = { components = { [3] = { 85, 0 }, [4] = { 96, 0 }, [6] = { 54, 0 }, [8] = { 15, 0 }, [10] = { 58, 0 }, [11] = { 250, 0 } }, props = { [0] = { -1, 0 } } },
    f = { components = { [3] = { 109, 0 }, [4] = { 99, 0 }, [6] = { 55, 0 }, [8] = { 14, 0 }, [10] = { 66, 0 }, [11] = { 258, 0 } }, props = { [0] = { -1, 0 } } },
  },
}

-- Places (Pillbox Hill Medical Center). The base game has no open interior
-- there, so everything is outside, at the main entrance and its driveway.
-- With a hospital MLO, put them inside (or move them in game: /movepoint).
Hospital = {
  blip = { coords = { x = 298.6, y = -584.5, z = 43.26 }, sprite = 61, color = 2, label = { en = "Hospital", fr = "Hôpital" } },
  cloakroom = { x = 295.6, y = -587.9, z = 43.2 },
  pharmacy = { x = 295.4, y = -581.0, z = 43.2 },
  reception = { x = 298.0, y = -584.2, z = 43.26 },
  garage = { x = 294.58, y = -574.76, z = 43.18 },
  vehicleSpawn = { x = 291.4, y = -580.3, z = 43.15, heading = 70.0 },
}

RLX.Localize(AmbulanceConfig)
RLX.Localize(Hospital)
