-- RLX Properties: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  door = "[E] {1}", door_inside = "[E] Porte",
  for_sale = "À vendre : {1}", blip_owned = "Logement : {1}",
  buy = "Acheter", buy_confirm = "Acheter {1} pour {2} $ ?", visit = "Visiter", enter = "Entrer", ring = "Sonner",
  lock = "Verrouiller la porte", unlock = "Déverrouiller la porte", raid = "Forcer la porte",
  leave = "Sortir", stash = "Rangement", wardrobe = "Garde-robe", manage = "Gérer",
  keys = "Clés", give_key = "Donner une clé à la personne la plus proche", remove_key = "Reprendre : {1}", no_keys = "Personne d'autre n'a de clé.",
  sell = "Revendre pour {1} $", sell_confirm = "Vendre {1} pour {2} $ ? Ses clés sont reprises.",
  bought = "{1} est à vous.", sold = "Vendu pour {1} $.",
  key_given = "{1} a maintenant une clé.", key_got = "Vous avez reçu une clé de {1}.", key_removed = "Clé reprise.",
  nobody_near = "Personne près de vous.", nobody_home = "Personne n'ouvre.",
  ring_title = "Sonnette", ring_text = "{1} sonne à la porte.", ring_refused = "Personne n'ouvre.",
  locked = "Porte verrouillée.", unlocked = "Porte déverrouillée.", raiding = "Forçage de la porte",
  -- Staff
  admin_title = "Logements", admin_create = "Créer un logement ici", admin_list = "Tous les logements ({1})",
  admin_label = "Nom", admin_interior = "Intérieur", admin_price = "Prix", admin_id = "Identifiant (vide : automatique)",
  admin_created = "Logement {1} créé.", admin_delete = "Supprimer", admin_delete_confirm = "Supprimer {1} ? Son propriétaire le perd.",
  admin_deleted = "Logement supprimé.", admin_owner = "Changer le propriétaire (numéro de citoyen, vide : personne)", admin_goto = "Aller à la porte",
  admin_move = "Déplacer la porte ici", admin_moved = "Porte déplacée.", admin_help = "Gérer les logements (staff)",
  owner_none = "À vendre", owner_of = "Propriétaire : {1}",
  no_money = "Pas assez d'argent en banque.",
  key_copy = "Faire un double de la clé", key_copy_help = "Une nouvelle clé, dans votre inventaire : donnez-la à qui vous voulez.", key_copied = "Double fait : la clé est dans votre inventaire.",
  locks = "Changer les serrures", locks_help = "Toutes les clés faites avant n'ouvrent plus rien. Vous recevez la nouvelle clé.",
  locks_confirm = "Changer les serrures pour {1} $ ? Toutes les autres clés ne marcheront plus.", locks_done = "Serrures changées : voici la nouvelle clé.",
  no_room = "Pas de place dans votre inventaire pour la nouvelle clé.",
  locksmith = "Appeler un serrurier (clés perdues)",
}
