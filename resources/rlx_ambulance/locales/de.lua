-- RLX Ambulance: Texte auf Deutsch. {1}, {2}... sind die an T() übergebenen Werte.

Locales = Locales or {}

Locales.de = {
  -- F6
  revive = "Wiederbeleben", revive_desc = "Herz-Lungen-Wiederbelebung bei der nächsten bewusstlosen Person.",
  heal_small = "Leichte Verletzung behandeln", heal_small_desc = "Ein Verband: etwas Gesundheit zurück.",
  heal_big = "Schwere Verletzung behandeln", heal_big_desc = "Ein Medikit: volle Gesundheit.",
  diagnose = "Untersuchen", diagnose_desc = "Der Zustand der nächsten Person.",
  put_in = "Ins Fahrzeug setzen", put_in_desc = "Die nächste Person, ins nächste Fahrzeug.",
  take_out = "Aus dem Fahrzeug holen", take_out_desc = "Die nächste Person steigt aus.",
  not_dead = "Diese Person ist nicht bewusstlos.", is_dead = "Diese Person ist bewusstlos: belebe sie zuerst wieder.",
  need_item = "Du brauchst: {1}.", reviving = "Wiederbelebung...", healing = "Behandlung...",
  revived = "{1} ist wieder bei uns.", reward = "Belohnung: {1} $.", healed_by = "Du wurdest behandelt.", heal_done = "Behandlung abgeschlossen.",
  diag_dead = "{1}: bewusstlos seit {2}.", diag_alive = "{1}: Gesundheit {2} %.", diag_min = "{1} min", diag_sec = "{1} s",
  no_vehicle = "Kein Fahrzeug in der Nähe.", no_seat = "Kein freier Sitz.", not_in_vehicle = "Diese Person ist in keinem Fahrzeug.",
  -- Notruf
  key_distress = "Hilfe rufen (bewusstlos)",
  hint_distress = "[{1}] Hilfe rufen", hint_sent = "Hilfe gerufen: {1} {1|Sanitäter|Sanitäter} im Dienst.", hint_nobody = "Notruf gesendet, aber kein Sanitäter ist im Dienst.",
  distress_title = "Bewusstlose Person", distress_text = "{1} braucht Hilfe.", distress_wait = "Hilfe wurde schon gerufen: warte {1} s.",
  -- Orte
  cloakroom = "Umkleide", cloakroom_help = "[E] Umkleide",
  duty_on = "Dienst antreten", duty_off = "Dienst beenden", now_on_duty = "Du bist im Dienst.", now_off_duty = "Du bist nicht im Dienst.",
  uniform = "Dienstkleidung", civilian = "Zivilkleidung",
  pharmacy = "Apotheke", pharmacy_help = "[E] Apotheke", take_item = "Nehmen", have = "du hast {1}/{2}", took = "Du nimmst {1} x{2}.", too_heavy = "Zu schwer.", full = "Du hast schon genug.",
  garage = "Fahrzeuge", garage_help = "[E] Fahrzeuge", store = "Fahrzeug einparken", spot_taken = "Der Platz ist belegt.", spawned = "Fahrzeug ausgeparkt: {1}.", stored = "Fahrzeug eingeparkt.", nothing_to_store = "Kein Dienstfahrzeug in der Nähe.", spawn_failed = "Das Fahrzeug konnte nicht ausgeparkt werden: {1}",
  reception = "Empfang", reception_help = "[E] Behandeln lassen", reception_text = "Für {1} $ behandeln lassen?", reception_ems = "Ein Sanitäter ist im Dienst: /ems <Nachricht>.", reception_progress = "Behandlung...", reception_done = "Du wurdest behandelt.", no_money = "Nicht genug Geld.",
  off_duty = "Du bist nicht im Dienst.",
}

Labels = Labels or {}

Labels.de = { ["Character"] = "Charakter", ["Lifeguard SUV"] = "Rettungsschwimmer-SUV", ["Hospital"] = "Krankenhaus" }
