-- RLX Vehicle Shop: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  open = "[E] Concession",
  category = "Catégorie", buy = "Acheter", payment = "Paiement",
  confirm_title = "Acheter ce véhicule ?", confirm_text = "{1} pour {2} $.",
  no_money = "Pas assez d'argent.", no_license = "Il vous faut un permis pour acheter un véhicule.",
  bought = "{1} acheté : plaque {2}.", delivered = "{1} acheté (plaque {2}) : la place est occupée, il vous attend au garage.",
  failed = "Achat impossible : {1}", log_bought = "Véhicule acheté",
}
