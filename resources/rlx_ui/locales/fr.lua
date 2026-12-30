-- RLX UI: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  ui_ok = "Valider",
  ui_cancel = "Annuler",
  ui_yes = "Oui",
  ui_no = "Non",
  ui_confirm = "Confirmer",
  ui_required = "« {1} » est obligatoire.",
  ui_min = "« {1} » : au moins {2}.",
  ui_max = "« {1} » : au plus {2}.",
  ui_keys_title = "Touches de RLX", ui_keys_help = "Cliquez sur une touche, puis appuyez sur celle que vous voulez (Échap : annuler). Gardé avec votre compte.",
  ui_press_key = "Appuyez…", ui_default = "Par défaut", ui_close = "Fermer",
  ui_menu_keys = "Entrée : choisir   ·   Retour arrière : fermer",
  request_accept = "Accepter", request_deny = "Refuser", request_waiting = "+{1} en attente",
}
