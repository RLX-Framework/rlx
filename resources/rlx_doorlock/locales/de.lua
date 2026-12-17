-- RLX Doorlock: Texte auf Deutsch. {1}, {2}... sind die an T() übergebenen Werte.

Locales = Locales or {}

Locales.de = {
  lock = "Tür abschließen", unlock = "Tür aufschließen", locked = "Tür abgeschlossen.", unlocked = "Tür aufgeschlossen.",
  state_locked = "~r~Abgeschlossen", state_open = "~g~Offen", no_key = "Du hast den Schlüssel für diese Tür nicht.",
  lockpicking = "Schloss wird geknackt...", picked = "Schloss geknackt.", pick_failed = "Fehlgeschlagen.", pick_broke = "Der Dietrich ist abgebrochen.", not_locked = "Diese Tür ist nicht abgeschlossen.",
  target_pick = "Schloss knacken", perm = "Abschließbare Türen erstellen und entfernen",
  create_help = "Eine abschließbare Tür erstellen (ziele auf sie)", remove_help = "Die nächste abschließbare Tür entfernen", list_help = "Liste der abschließbaren Türen",
  aim = "Ziele auf eine Tür (zwei für Doppeltüren).", hint_pick = "Tür wählen", hint_done = "Fertig", hint_cancel = "Abbrechen",
  not_door = "Das ist keine Tür (kein Objekt anvisiert).", picked_door = "Tür {1} gewählt.", cancelled = "Erstellung abgebrochen.",
  form_title = "Neue Tür", form_label = "Name", form_job = "Jobs oder Gangs (durch Kommas getrennt)", form_item = "Gegenstand, der sie öffnet (optional)",
  form_locked = "Beim Start", opt_locked = "Abgeschlossen", opt_open = "Offen", form_autolock = "Schließt sich selbst wieder ab (Sekunden, 0: nein)",
  created = "Tür \"{1}\" erstellt.", removed = "Tür \"{1}\" entfernt.", none_near = "Keine im Spiel erstellte Tür im Umkreis von 3 m.",
  config_door = "Diese Tür stammt aus der Config: entferne sie aus shared/config.lua.", list = "{1} {1|Tür|Türen}: {2}", refused = "Verweigert: {1}",
}

Labels = Labels or {}

Labels.de = {
  ["Mission Row PD: entrance"] = "Mission Row PD: Eingang", ["Mission Row PD: locker room"] = "Mission Row PD: Umkleide",
  ["Mission Row PD: captain's office"] = "Mission Row PD: Büro des Captains", ["Mission Row PD: armory"] = "Mission Row PD: Waffenkammer",
  ["Mission Row PD: stairs to the cells"] = "Mission Row PD: Treppe zu den Zellen", ["Mission Row PD: cells"] = "Mission Row PD: Zellen",
  ["Cell 1"] = "Zelle 1", ["Cell 2"] = "Zelle 2", ["Cell 3"] = "Zelle 3", ["Mission Row PD: roof"] = "Mission Row PD: Dach",
}
