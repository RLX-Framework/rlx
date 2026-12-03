-- RLX Inventory: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  inv_title = "Inventaire",
  inv_use = "Utiliser",
  inv_give = "Donner",
  inv_close = "Fermer",
  inv_ground = "Sol",
  inv_weight = "{1} / {2} kg",
  inv_empty = "Votre inventaire est vide.",
  inv_count = "Quantité",
  inv_deposit = "Déposer",
  inv_take = "Prendre",
  stash_empty = "Ce coffre est vide.",
  nobody_near = "Personne à côté de vous.", inv_help = "Ouvrir l'inventaire",
  inv_in_hand = "En main", inv_rounds = "{1} balles", inv_condition = "État {1} %", inv_serial = "N° {1}",
  inv_owner = "Enregistrée : {1}", inv_attachments = "{1} accessoire(s)",
  inv_split = "Diviser", inv_drop = "Jeter", inv_take_all = "Tout prendre", inv_give_money = "Donner du liquide (la quantité tapée)",
  inv_magazine = "Chargeur", inv_spare = "Réserve", inv_state = "État", inv_serial_k = "N° de série", inv_attach_k = "Accessoires", inv_weight_k = "Poids",
  inv_tips = "Quantité vide = toute la pile. Glisser vers le sol : jeter. Vers Utiliser ou Donner : l'action. Clic droit : plus d'actions.",
}
