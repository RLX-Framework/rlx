-- RLX Ambulance: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  -- F6
  revive = "Réanimer", revive_desc = "Massage cardiaque sur la personne inconsciente la plus proche.",
  heal_small = "Soigner une blessure légère", heal_small_desc = "Un bandage : un peu de santé.",
  heal_big = "Soigner une blessure grave", heal_big_desc = "Une trousse de soins : toute la santé.",
  diagnose = "Diagnostic", diagnose_desc = "L'état de la personne la plus proche.",
  put_in = "Mettre dans le véhicule", put_in_desc = "La personne la plus proche, dans le véhicule le plus proche.",
  take_out = "Sortir du véhicule", take_out_desc = "La personne la plus proche descend.",
  not_dead = "Cette personne n'est pas inconsciente.", is_dead = "Cette personne est inconsciente : réanimez-la d'abord.",
  need_item = "Il vous faut : {1}.", reviving = "Massage cardiaque...", healing = "Soins...",
  revived = "{1} revient à lui.", reward = "Prime : {1} $.", healed_by = "Vous avez été soigné.", heal_done = "Soins terminés.",
  diag_dead = "{1} : inconscient depuis {2}.", diag_alive = "{1} : santé {2} %.", diag_min = "{1} min", diag_sec = "{1} s",
  no_vehicle = "Aucun véhicule à proximité.", no_seat = "Aucune place libre.", not_in_vehicle = "Cette personne n'est pas dans un véhicule.",
  -- Détresse
  key_distress = "Appeler les secours (inconscient)",
  hint_distress = "[{1}] Appeler les secours", hint_sent = "Secours prévenus : {1} ambulancier(s) en service.", hint_nobody = "Appel envoyé, mais aucun ambulancier n'est en service.",
  distress_title = "Personne inconsciente", distress_text = "{1} a besoin d'aide.", distress_wait = "Les secours sont déjà prévenus : attendez {1} s.",
  -- Lieux
  cloakroom = "Vestiaire", cloakroom_help = "[E] Vestiaire",
  duty_on = "Prendre le service", duty_off = "Quitter le service", now_on_duty = "Vous êtes en service.", now_off_duty = "Vous n'êtes plus en service.",
  uniform = "Tenue de service", civilian = "Tenue civile",
  pharmacy = "Pharmacie", pharmacy_help = "[E] Pharmacie", take_item = "Prendre", have = "vous en avez {1}/{2}", took = "Vous prenez {1} x{2}.", too_heavy = "Trop lourd.", full = "Vous en avez déjà assez.",
  garage = "Véhicules", garage_help = "[E] Véhicules", store = "Ranger le véhicule", spot_taken = "La place est occupée.", spawned = "Véhicule sorti : {1}.", stored = "Véhicule rangé.", nothing_to_store = "Aucun véhicule de service à proximité.", spawn_failed = "Le véhicule n'a pas pu sortir : {1}",
  reception = "Accueil", reception_help = "[E] Se faire soigner", reception_text = "Être soigné pour {1} $ ?", reception_ems = "Un ambulancier est en service : /ems <message>.", reception_progress = "Soins...", reception_done = "Vous avez été soigné.", no_money = "Pas assez d'argent.",
  off_duty = "Vous n'êtes pas en service.",
}
