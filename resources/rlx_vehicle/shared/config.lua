-- RLX Vehicle: seatbelt and vehicle menu.

VehicleConfig = {
  seatbelt = {
    enabled = true,
    -- Key: the RLX action "seatbelt" (B by default, Esc > Settings > Key Bindings).
    -- Ejected without a seatbelt when the speed drops at once above this threshold (km/h).
    ejectSpeed = 50.0,
    -- Also let GTA throw unbuckled players through the windshield (its own ragdoll).
    nativeEject = true,
    -- Classes without a seatbelt: 8 motorcycles, 13 bikes, 14 boats, 15 helicopters, 16 planes, 21 trains.
    noBelt = { [8] = true, [13] = true, [14] = true, [15] = true, [16] = true, [21] = true },
  },
  menu = { enabled = true }, -- key: the RLX action "vehmenu" (F7 by default, game settings)
}

