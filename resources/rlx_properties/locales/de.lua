-- RLX Properties: Texte auf Deutsch. {1}, {2}... sind die an T() übergebenen Werte.

Locales = Locales or {}

Locales.de = {
  door = "[E] {1}", door_inside = "[E] Tür",
  for_sale = "Zu verkaufen: {1}", blip_owned = "Zuhause: {1}",
  buy = "Kaufen", buy_confirm = "{1} für {2} $ kaufen?", visit = "Besichtigen", enter = "Betreten", ring = "Klingeln",
  lock = "Tür abschließen", unlock = "Tür aufschließen", raid = "Tür aufbrechen",
  leave = "Verlassen", stash = "Lager", wardrobe = "Kleiderschrank", manage = "Verwalten",
  keys = "Schlüssel", give_key = "Der nächsten Person einen Schlüssel geben", remove_key = "Zurücknehmen: {1}", no_keys = "Sonst hat niemand einen Schlüssel.",
  sell = "Für {1} $ zurückverkaufen", sell_confirm = "{1} für {2} $ verkaufen? Die Schlüssel werden zurückgenommen.",
  bought = "{1} gehört jetzt dir.", sold = "Für {1} $ verkauft.",
  key_given = "{1} hat jetzt einen Schlüssel.", key_got = "Du hast einen Schlüssel für {1} bekommen.", key_removed = "Schlüssel zurückgenommen.",
  nobody_near = "Niemand in deiner Nähe.", nobody_home = "Niemand öffnet.",
  ring_title = "Klingel", ring_text = "{1} klingelt an der Tür.", ring_refused = "Niemand öffnet.",
  locked = "Tür abgeschlossen.", unlocked = "Tür aufgeschlossen.", raiding = "Tür wird aufgebrochen",
  -- Team
  admin_title = "Immobilien", admin_create = "Hier eine Immobilie erstellen", admin_list = "Alle Immobilien ({1})",
  admin_label = "Name", admin_interior = "Innenraum", admin_price = "Preis", admin_id = "Id (leer: automatisch)",
  admin_created = "Immobilie {1} erstellt.", admin_delete = "Löschen", admin_delete_confirm = "{1} löschen? Der Besitzer verliert sie.",
  admin_deleted = "Immobilie gelöscht.", admin_owner = "Besitzer festlegen (Bürger-ID, leer: niemand)", admin_goto = "Zur Tür gehen",
  admin_move = "Die Tür hierher verschieben", admin_moved = "Tür verschoben.", admin_help = "Die Immobilien verwalten (Team)",
  owner_none = "Zu verkaufen", owner_of = "Besitzer: {1}",
  no_money = "Nicht genug Geld auf der Bank.",
  key_copy = "Einen Nachschlüssel machen", key_copy_help = "Ein neuer Schlüssel, in deinem Inventar: gib ihn, wem du willst.", key_copied = "Nachschlüssel gemacht: er ist in deinem Inventar.",
  locks = "Schlösser austauschen", locks_help = "Kein früher gemachter Schlüssel öffnet mehr. Du bekommst den neuen Schlüssel.",
  locks_confirm = "Die Schlösser für {1} $ austauschen? Alle anderen Schlüssel funktionieren nicht mehr.", locks_done = "Schlösser getauscht: hier ist der neue Schlüssel.",
  no_room = "Kein Platz in deinem Inventar für den neuen Schlüssel.",
  locksmith = "Einen Schlüsseldienst rufen (Schlüssel verloren)",
}
