-- RLX Fuel: vehicle fuel, stations, jerry can.
-- The level (0 to 100) follows the vehicle for every player (entity meta
-- "rlx:fuel"); owned vehicles keep theirs in the garage.

FuelConfig = {
  -- Consumption in % per second with the engine on, at idle and at max revs.
  idle = 0.006, full = 0.09,
  -- Per vehicle class (getVehicleClass): 13 = bikes, 14 = boats, 15 = helicopters, 16 = planes, 21 = trains.
  classes = { [8] = 0.6, [13] = 0.0, [14] = 1.4, [15] = 2.2, [16] = 2.5, [21] = 0.0 },
  -- Vehicle never seen (traffic, /car): random level between these two values.
  startMin = 35, startMax = 85,
  -- Price of 1 % of tank, and accepted accounts.
  pricePerPercent = 3, payment = { "money", "bank" },
  -- Jerry can: price, % added.
  jerrycan = { item = "jerrycan", price = 120, amount = 25 },
  -- Pumps (map scenery models): Alt targeting (rlx_target).
  pumpModels = { "prop_gas_pump_1a", "prop_gas_pump_1b", "prop_gas_pump_1c", "prop_gas_pump_1d", "prop_vintage_pump", "prop_gas_pump_old2", "prop_gas_pump_old3" },
  -- Without rlx_target: one point per station (E) and a blip.
  points = true, blips = true,
  stations = {
    { x = 49.42, y = 2778.79, z = 58.04 }, { x = 263.89, y = 2606.46, z = 44.98 }, { x = 1039.96, y = 2671.13, z = 39.55 },
    { x = 1207.26, y = 2660.18, z = 37.90 }, { x = 2539.69, y = 2594.19, z = 37.94 }, { x = 2679.86, y = 3263.95, z = 55.24 },
    { x = 2005.06, y = 3773.89, z = 32.40 }, { x = 1687.16, y = 4929.39, z = 42.08 }, { x = 1701.31, y = 6416.03, z = 32.76 },
    { x = 179.86, y = 6602.84, z = 31.87 }, { x = -94.46, y = 6419.59, z = 31.49 }, { x = -2554.99, y = 2334.40, z = 33.08 },
    { x = -1800.38, y = 803.66, z = 138.65 }, { x = -1437.62, y = -276.75, z = 46.21 }, { x = -2096.24, y = -320.29, z = 13.17 },
    { x = -724.62, y = -935.16, z = 19.21 }, { x = -526.02, y = -1211.00, z = 18.18 }, { x = -70.21, y = -1761.79, z = 29.53 },
    { x = 265.65, y = -1261.31, z = 29.29 }, { x = 819.65, y = -1028.85, z = 26.40 }, { x = 1208.95, y = -1402.57, z = 35.22 },
    { x = 1181.38, y = -330.85, z = 69.32 }, { x = 620.84, y = 269.10, z = 103.09 }, { x = 2581.32, y = 362.04, z = 108.47 },
    { x = 176.63, y = -1562.03, z = 29.26 }, { x = -319.29, y = -1471.72, z = 30.55 }, { x = 1784.32, y = 3330.55, z = 41.25 },
  },
}

