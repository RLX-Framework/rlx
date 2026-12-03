-- RLX IPL: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  perm = "Charger ou retirer des IPL (/ipl)",
  help = "IPL : list [famille] | on <id> | off <id> | group <famille> on|off | set <id> <décor> on|off | reset",
  listed = "{1} entrée(s) : la liste est dans la console F8 et celle du serveur.", loaded = "{1} : chargé", removed = "{1} : retiré",
  group = "{1} entrée(s) de {2} : {3}", set = "décor {1} : {2}", reset = "Retour à la configuration de départ.",
  unknown = "inconnu : {1}", unknown_interior = "intérieur inconnu : {1}", bad_set = "décor invalide",
}
