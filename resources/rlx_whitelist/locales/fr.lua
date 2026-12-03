-- RLX Whitelist: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  on = "activée", off = "désactivée", state = "Liste blanche {1}.", help = "Liste blanche : status, on, off, add, addplayer, remove",
  no_capability = "{1} : la ressource n'a pas la capacité players.whitelist (panneau d'administration)", exists = "déjà dans la liste",
  not_found = "pas dans la liste", invalid = "numéro de compte LS:MP invalide (c'est le « LS:MP ID » du profil sur lsmp.gg, pas l'id du joueur en jeu : pour un joueur connecté, utilisez /whitelist addplayer <id>)",
  failed = "{1} : {2}", w_enable = "activation", w_add = "ajout", w_remove = "retrait",
  no_player = "Joueur introuvable ou sans compte LS:MP.", added_player = "{1} ({2}) ajouté à la liste blanche.",
  usage = "Utilisation : /whitelist {1} <numéro de compte> | name <pseudo> | ip <adresse>",
  looks_like_id = "« {1} » ressemble à un id de joueur, pas à un numéro de compte LS:MP. Pour un joueur connecté : /whitelist addplayer {1}",
  added = "Ajouté : {1} {2}", removed = "Retiré : {1} {2}", actions = "Actions : status, on, off, add, addplayer, remove",
  log_added = "Ajouté à la liste blanche", log_removed = "Retiré de la liste blanche",
}
