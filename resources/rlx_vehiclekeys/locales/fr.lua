-- RLX Vehicle Keys: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  locked = "Véhicule verrouillé.", unlocked = "Véhicule déverrouillé.", no_keys = "Vous n'avez pas les clés.",
  none = "Aucun véhicule à vous à portée.", trunk_locked = "Le véhicule est verrouillé.",
  gave = "Vous donnez la clé de {1} à {2}.", got = "{1} vous donne la clé de {2}.", too_far = "Son véhicule est trop loin.",
  need_vehicle = "Soyez dans un véhicule dont vous avez la clé, ou à côté.", lockpicking = "Crochetage...", picked = "Serrure crochetée.",
  pick_failed = "Raté.", pick_broke = "Le crochet a cassé.", not_locked = "Ce véhicule n'est pas verrouillé.",
  target_lock = "Verrouiller / déverrouiller", target_pick = "Crocheter la serrure", give_help = "Donner la clé de son véhicule au joueur le plus proche",
}
