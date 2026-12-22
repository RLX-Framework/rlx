-- RLX Basics: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  eating = "Vous mangez.", drinking = "Vous buvez.", bandage_progress = "Bandage...", bandage_done = "Bandage appliqué.",
  repair_progress = "Réparation...", repaired = "Véhicule réparé.", no_vehicle_near = "Aucun véhicule à réparer à côté.",
  card_title = "Carte d'identité · San Andreas", card_born = "Né(e) le", card_sex = "Sexe", card_female = "Femme", card_male = "Homme",
  card_height = "Taille", card_citizen = "N° citoyen", card_shown = "Vous montrez votre carte d'identité.",
  shop = "Distributeur", shop_help = "[E] Distributeur", shop_cash = "Liquide : {1} $", how_many = "Combien ?", quantity = "Quantité",
  too_heavy = "Vous ne pouvez pas porter tout ça.", no_money = "Pas assez d'argent.", bought = "Acheté : {1} × {2} pour {3} $",
  pay_help = "Donner du liquide à un joueur proche", bad_player = "Joueur invalide.", bad_amount = "Montant invalide.",
  too_far = "Ce joueur est trop loin.", paid = "Vous avez donné {1} $ à {2}.", got_paid = "{1} vous a donné {2} $.",
  repair = "Réparer le véhicule", repair_desc = "Le véhicule le plus proche.",
  impound = "Mettre en fourrière", impound_desc = "Le véhicule le plus proche (vide).", occupied = "Quelqu'un est dans ce véhicule.",
  impounding = "Fourrière...", impounded = "Véhicule envoyé à la fourrière.", impound_failed = "Impossible de déplacer ce véhicule.",
  screendemo_help = "Écran d'exemple : sur le mur que vous regardez (off : le retirer)", screendemo_on = "Écran posé (gardé après redémarrage).", screendemo_off = "Écran retiré.", screendemo_nowall = "Regardez un mur à moins de 25 m.",
  guidedemo_help = "PNJ d'exemple à qui parler, devant vous (off : le retirer)", guidedemo_on = "Le guide est là (gardé après redémarrage). Visez-le (Alt) > Parler.", guidedemo_off = "Guide retiré.", guidedemo_nowhere = "Vous n'êtes pas en jeu.",
  guide_name = "Guide", guide_talk = "Parler", guide_hello = "Salut ! Je suis là pour te montrer ce que RLX sait faire. Qu'est-ce qui te tente ?",
  guide_race = "Une course à pied !", guide_tour = "Fais-moi visiter (caméra)", guide_notes_opt = "Prendre des notes avec moi", guide_bye = "Rien, salut",
  guide_go = "GO", guide_race_done = "TERMINÉ", guide_race_failed = "Course perdue ({1}).",
  guide_tour_done = "Belle vue, non ?", guide_tour_skipped = "Visite passée.",
  guide_gift_opt = "Tu as quelque chose pour moi ?", guide_gift_text = "Le guide te donne 6 ferrailles et 3 rubans adhésifs, pour fabriquer à son établi.",
  guide_gift_yes = "Reçu ! Vise l'établi (Alt) > Fabriquer.", guide_gift_no = "Cadeau refusé.", guide_gift_late = "Pas de réponse.",
  plant_label = "Plant de chanvre", plant_water = "Arroser", plant_harvest = "Récolter", plant_dig = "Déterrer",
  guide_bench = "Établi du guide", guide_craft = "Fabriquer", guide_tools = "Outils",
  guide_notes = "Prise de notes", guide_notes_done = "Notes prises.", guide_notes_cancelled = "Annulé.",
  hall_title = "Mairie", hall_subtitle = "Papiers perdus ? De nouveaux ici.", hall_open = "[E] Mairie",
  hall_id = "Nouvelle carte d'identité", hall_license = "Nouvelle carte : {1}", hall_papers = "Carte grise · {1}",
  hall_done = "Voici vos papiers.", hall_failed = "Impossible.", vest_putting = "Enfilage du gilet",
}
