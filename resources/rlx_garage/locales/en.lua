-- RLX Garage: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  open_garage = "[E] Garage", open_impound = "[E] Impound", store_here = "[E] Store vehicle",
  my_vehicles = "My vehicles", empty = "No vehicle here.",
  stored = "Stored", out = "Out", elsewhere = "Garage: {1}", impounded = "Impounded",
  take_out = "Take out", spot_taken = "The exit spot is taken.",
  taken_out = "{1} ({2}) taken out.", stored_ok = "{1} ({2}) stored.",
  not_yours = "This vehicle is not yours.", not_in_vehicle = "You must be driving.",
  fee = "Fee: ${1}", recovered = "{1} recovered from the impound.", no_money = "Not enough money for the impound.",
  still_out = "This vehicle is still somewhere out there.",
}
