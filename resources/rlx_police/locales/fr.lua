-- RLX Police: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  -- F6
  cuff = "Menotter / démenotter", cuff_desc = "La personne la plus proche.",
  escort = "Escorter", escort_desc = "Tenir la personne menottée la plus proche (encore : la lâcher).",
  put_in = "Mettre dans le véhicule", put_in_desc = "La personne la plus proche, à l'arrière du véhicule le plus proche.",
  take_out = "Sortir du véhicule", take_out_desc = "La personne la plus proche descend.",
  search = "Fouiller", search_desc = "Les poches de la personne la plus proche, et saisir.",
  fine = "Amende", fine_desc = "Une amende pour la personne la plus proche.",
  jail = "Envoyer en prison", jail_desc = "Pénitencier de Bolingbroke.",
  idcard = "Contrôle d'identité", idcard_desc = "La carte d'identité de la personne la plus proche.",
  licenses = "Permis", licenses_desc = "Voir et retirer les permis de la personne la plus proche.",
  vehinfo = "Infos du véhicule", vehinfo_desc = "Plaque, modèle et propriétaire du véhicule le plus proche.",
  unlock = "Crocheter le véhicule", unlock_desc = "Forcer la serrure du véhicule le plus proche.",
  objects = "Objets de voirie", objects_desc = "Poser des cônes et des barrières, ou en reprendre un.",
  -- Cuffs, escort, vehicle
  now_cuffed = "{1} est menotté.", now_free = "{1} est démenotté.", you_cuffed = "Vous êtes menotté.", you_uncuffed = "Vous êtes démenotté.",
  not_cuffed = "Cette personne n'est pas menottée.", escort_on = "Vous escortez {1}.", escort_off = "Vous lâchez {1}.",
  no_vehicle = "Aucun véhicule à proximité.", no_seat = "Aucune place libre.", not_in_vehicle = "Cette personne n'est pas dans un véhicule.",
  -- Fouille
  search_ask = "{1} veut vous fouiller.", search_refused = "La personne refuse.", search_title = "Fouille : {1}",
  search_empty = "Rien à saisir.", seize = "Saisir", seize_count = "Combien ?", seized = "Saisi : {1} x{2}.", seized_target = "Un agent a saisi : {1} x{2}.",
  weapon = "Arme", ammo = "{1} munitions", cash = "Liquide", dirty = "Argent sale", too_heavy = "Trop lourd pour vous.",
  -- Amende
  fine_title = "Amende : {1}", fine_custom = "Autre montant", fine_amount = "Montant", fine_reason = "Motif",
  fine_sent = "Amende de {1} $ pour {2}.", fine_paid = "Vous avez reçu une amende de {1} $ ({2}).", fine_no_money = "Pas assez d'argent en banque : l'amende n'est pas payée.",
  -- Prison
  jail_minutes = "Minutes", jail_reason = "Motif", jail_grade = "Votre grade est trop bas.",
  jailed = "{1} part en prison pour {2} min.", you_jailed = "Prison : {1} min ({2}).", jail_left = "Prison : {1}", released = "Vous êtes libre.",
  jail_back = "Vous ne pouvez pas quitter la prison.", not_jailed = "Cette personne n'est pas en prison.", unjail_done = "{1} est libéré.",
  unjail_help = "Libérer un prisonnier", jail_help = "Envoyer un joueur en prison",
  -- Identité, permis, véhicules
  card_title = "Carte d'identité", card_born = "Né(e) le", card_citizen = "Citoyen n°", card_job = "Métier",
  no_licenses = "Aucun permis.", license_revoke = "Retirer : {1} ?", license_revoked = "Permis retiré : {1}.", license_revoked_target = "Un agent vous a retiré : {1}.",
  veh_info = "Plaque {1} — {2} — propriétaire : {3}.", veh_unknown = "inconnu", veh_none = "personne (non immatriculé)",
  unlocking = "Crochetage...", unlocked = "Véhicule déverrouillé.",
  -- Objets
  place = "Poser : {1}", remove_obj = "Reprendre l'objet le plus proche", placed = "Objet posé.", removed = "Objet repris.", no_object = "Aucun objet de police à proximité.", too_many = "Vous avez posé trop d'objets ({1}).", too_far = "Trop loin.",
  -- Lieux
  cloakroom = "Vestiaire", cloakroom_help = "[E] Vestiaire",
  duty_on = "Prendre le service", duty_off = "Quitter le service", now_on_duty = "Vous êtes en service.", now_off_duty = "Vous n'êtes plus en service.",
  uniform = "Tenue de service", civilian = "Tenue civile",
  armory = "Armurerie", armory_help = "[E] Armurerie", take = "Prendre", give_back = "Rendre toutes les armes de service", vest = "Gilet pare-balles", stash = "Coffre du commissariat",
  weapon_taken = "Arme prise.", weapons_back = "Armes de service rendues.", vest_on = "Gilet mis.",
  need_cuffs = "Il vous faut des menottes (armurerie).", equipment_taken = "Pris : c'est dans votre inventaire.", badge = "Votre insigne", badge_taken = "Votre insigne est dans votre inventaire.",
  garage = "Véhicules", garage_help = "[E] Véhicules", store = "Ranger le véhicule", spot_taken = "La place est occupée.", spawned = "Véhicule sorti : {1}.", stored = "Véhicule rangé.", nothing_to_store = "Aucun véhicule de service à proximité.", spawn_failed = "Le véhicule n'a pas pu sortir : {1}",
  off_duty = "Vous n'êtes pas en service.",
  -- Coups de feu
  shots_title = "Coups de feu", shots_text = "Des tirs ont été entendus dans le secteur.",
}
