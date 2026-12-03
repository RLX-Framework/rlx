-- RLX Garage: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  open_garage = "[E] Garage", open_impound = "[E] Fourrière", store_here = "[E] Ranger le véhicule",
  my_vehicles = "Mes véhicules", empty = "Aucun véhicule ici.",
  stored = "Rangé", out = "Dehors", elsewhere = "Garage : {1}", impounded = "À la fourrière",
  take_out = "Sortir", spot_taken = "La place de sortie est occupée.",
  taken_out = "{1} ({2}) sorti.", stored_ok = "{1} ({2}) rangé.",
  not_yours = "Ce véhicule ne vous appartient pas.", not_in_vehicle = "Vous devez être au volant.",
  fee = "Frais : {1} $", recovered = "{1} récupéré à la fourrière.", no_money = "Pas assez d'argent pour la fourrière.",
  still_out = "Ce véhicule est encore quelque part dehors.",
}
