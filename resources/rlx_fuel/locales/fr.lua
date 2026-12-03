-- RLX Fuel: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  pump = "[E] Pompe à essence", station = "Station-service", refuel = "Faire le plein", buy_can = "Acheter un jerrican ({1} $)",
  no_vehicle = "Aucun véhicule près de la pompe.", on_foot = "Descendez du véhicule pour faire le plein.", full = "Le réservoir est plein.", how_much = "Combien de % ? (plein : {1})",
  payment = "Paiement", no_money = "Pas assez d'argent.", refueling = "Plein en cours...", done = "Plein fait : +{1} % pour {2} $.",
  can_bought = "Jerrican acheté.", can_used = "Jerrican vidé dans le réservoir.", too_heavy = "Vous ne pouvez pas porter ça.",
  engine_off = "Arrêtez le moteur.",
}
