-- RLX Doorlock: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  lock = "Verrouiller la porte", unlock = "Déverrouiller la porte", locked = "Porte verrouillée.", unlocked = "Porte déverrouillée.",
  state_locked = "~r~Verrouillé", state_open = "~g~Ouvert", no_key = "Vous n'avez pas la clé de cette porte.",
  lockpicking = "Crochetage...", picked = "Serrure crochetée.", pick_failed = "Raté.", pick_broke = "Le crochet a cassé.", not_locked = "Cette porte n'est pas verrouillée.",
  target_pick = "Crocheter la serrure", perm = "Créer et retirer des portes verrouillables",
  create_help = "Créer une porte verrouillable (visez-la)", remove_help = "Retirer la porte verrouillable la plus proche", list_help = "Lister les portes verrouillables",
  aim = "Visez une porte (deux pour une double porte).", hint_pick = "Choisir la porte", hint_done = "Terminer", hint_cancel = "Annuler",
  not_door = "Ce n'est pas une porte (aucun objet visé).", picked_door = "Porte {1} choisie.", cancelled = "Création annulée.",
  form_title = "Nouvelle porte", form_label = "Nom", form_job = "Métiers ou gangs (séparés par des virgules)", form_item = "Objet qui ouvre (facultatif)",
  form_locked = "Au démarrage", opt_locked = "Verrouillée", opt_open = "Ouverte", form_autolock = "Reverrouillage automatique (secondes, 0 : non)",
  created = "Porte « {1} » créée.", removed = "Porte « {1} » retirée.", none_near = "Aucune porte créée en jeu à moins de 3 m.",
  config_door = "Cette porte vient de la config : retirez-la de shared/config.lua.", list = "{1} porte(s) : {2}", refused = "Refusé : {1}",
}
