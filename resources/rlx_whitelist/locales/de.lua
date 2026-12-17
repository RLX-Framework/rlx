-- RLX Whitelist: Texte auf Deutsch. {1}, {2}... sind die an T() übergebenen Werte.

Locales = Locales or {}

Locales.de = {
  on = "an", off = "aus", state = "Whitelist {1}.", help = "Whitelist: status, on, off, add, addplayer, remove",
  no_capability = "{1}: der Ressource fehlt die Fähigkeit players.whitelist (Admin-Panel)", exists = "bereits in der Liste",
  not_found = "nicht in der Liste", invalid = "ungültige LS:MP-Kontonummer (es ist die \"LS:MP ID\" des lsmp.gg-Profils, nicht die Spieler-ID im Spiel: für einen verbundenen Spieler nutze /whitelist addplayer <id>)",
  failed = "{1}: {2}", w_enable = "Umschalten", w_add = "Hinzufügen", w_remove = "Entfernen",
  no_player = "Spieler nicht gefunden oder ohne LS:MP-Konto.", added_player = "{1} ({2}) zur Whitelist hinzugefügt.",
  usage = "Verwendung: /whitelist {1} <Kontonummer> | name <Spitzname> | ip <Adresse>",
  looks_like_id = "\"{1}\" sieht wie eine Spieler-ID aus, nicht wie eine LS:MP-Kontonummer. Für einen verbundenen Spieler: /whitelist addplayer {1}",
  added = "Hinzugefügt: {1} {2}", removed = "Entfernt: {1} {2}", actions = "Aktionen: status, on, off, add, addplayer, remove",
  log_added = "Zur Whitelist hinzugefügt", log_removed = "Von der Whitelist entfernt",
}
