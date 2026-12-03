-- RLX Fuel: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  pump = "[E] Fuel pump", station = "Gas station", refuel = "Refuel", buy_can = "Buy a jerrycan (${1})",
  no_vehicle = "No vehicle near the pump.", on_foot = "Get out of the vehicle to refuel.", full = "The tank is full.", how_much = "How many %? (full: {1})",
  payment = "Payment", no_money = "Not enough money.", refueling = "Refueling...", done = "Refueled: +{1} % for ${2}.",
  can_bought = "Jerrycan bought.", can_used = "Jerrycan emptied into the tank.", too_heavy = "You cannot carry this.",
  engine_off = "Turn the engine off.",
}
