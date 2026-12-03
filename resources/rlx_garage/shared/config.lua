-- RLX Garage: garages and impound, on RLX's owned vehicles.
--
-- Garage: "point" (terminal: list of vehicles), "spawn" (where the vehicle
-- comes out), "store" (where you store it, at the wheel).
-- Impound: vehicles taken out then lost (destroyed, deleted,
-- server restarted) are recovered for a fee.

GarageConfig = {
  -- true: a vehicle stored in any garage comes out of any garage.
  anyGarage = false,
  -- Vehicles of a garage where they are not, if they cannot come out here.
  showOthers = true,
  -- The spawn spot is taken if a vehicle is within this radius (meters).
  spotRadius = 3.0,
}

Garages = {
  {
    id = "pillbox", label = { en = "Pillbox garage", fr = "Garage de Pillbox" },
    point = { x = 213.8, y = -808.5, z = 31.0 },
    spawn = { x = 229.7, y = -800.1, z = 30.5, heading = 157.8 },
    store = { x = 215.1, y = -791.4, z = 30.8 },
  },
  {
    id = "sandy", label = { en = "Sandy Shores garage", fr = "Garage de Sandy Shores" },
    point = { x = 1737.6, y = 3710.2, z = 34.1 },
    spawn = { x = 1737.8, y = 3719.3, z = 33.9, heading = 21.2 },
    store = { x = 1722.7, y = 3713.7, z = 34.2 },
  },
  {
    id = "paleto", label = { en = "Paleto Bay garage", fr = "Garage de Paleto Bay" },
    point = { x = 105.4, y = 6613.6, z = 32.4 },
    spawn = { x = 128.8, y = 6623.0, z = 31.8, heading = 315.0 },
    store = { x = 126.4, y = 6608.4, z = 31.9 },
  },
}

Impounds = {
  {
    id = "impound", label = { en = "Impound", fr = "Fourrière" },
    fee = 500, account = "bank", society = nil, -- the money goes to this company (e.g. "mechanic")
    point = { x = 409.3, y = -1623.1, z = 29.3 },
    spawn = { x = 405.6, y = -1643.4, z = 27.6, heading = 229.5 },
  },
}

-- Labels written { en = "...", fr = "..." } become the server's language (Config.Locale of rlx).
RLX.Localize(Garages); RLX.Localize(Impounds)
