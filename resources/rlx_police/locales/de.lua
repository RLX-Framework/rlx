-- RLX Police: Texte auf Deutsch. {1}, {2}... sind die an T() übergebenen Werte.

Locales = Locales or {}

Locales.de = {
  -- F6
  cuff = "Fesseln / lösen", cuff_desc = "Die nächste Person.",
  escort = "Abführen", escort_desc = "Die nächste gefesselte Person festhalten (erneut: loslassen).",
  put_in = "Ins Fahrzeug setzen", put_in_desc = "Die nächste Person, hinten ins nächste Fahrzeug.",
  take_out = "Aus dem Fahrzeug holen", take_out_desc = "Die nächste Person steigt aus.",
  search = "Durchsuchen", search_desc = "Die Taschen der nächsten Person durchsuchen und beschlagnahmen.",
  fine = "Bußgeld", fine_desc = "Ein Bußgeld für die nächste Person.",
  jail = "Ins Gefängnis schicken", jail_desc = "Bolingbroke-Strafanstalt.",
  idcard = "Ausweis prüfen", idcard_desc = "Der Ausweis der nächsten Person.",
  licenses = "Lizenzen", licenses_desc = "Die Lizenzen der nächsten Person ansehen und entziehen.",
  vehinfo = "Fahrzeuginfo", vehinfo_desc = "Kennzeichen, Modell und Halter des nächsten Fahrzeugs.",
  unlock = "Fahrzeug öffnen", unlock_desc = "Das Schloss des nächsten Fahrzeugs aufbrechen.",
  objects = "Straßenobjekte", objects_desc = "Kegel und Absperrungen aufstellen oder eine zurücknehmen.",
  -- Handschellen, Abführen, Fahrzeug
  now_cuffed = "{1} ist gefesselt.", now_free = "{1} ist nicht mehr gefesselt.", you_cuffed = "Du bist gefesselt.", you_uncuffed = "Du bist nicht mehr gefesselt.",
  not_cuffed = "Diese Person ist nicht gefesselt.", escort_on = "Du führst {1} ab.", escort_off = "Du lässt {1} los.",
  no_vehicle = "Kein Fahrzeug in der Nähe.", no_seat = "Kein freier Sitz.", not_in_vehicle = "Diese Person ist in keinem Fahrzeug.",
  -- Durchsuchung
  search_ask = "{1} möchte dich durchsuchen.", search_refused = "Die Person weigert sich.", search_title = "Durchsuchung: {1}",
  search_empty = "Nichts zu beschlagnahmen.", seize = "Beschlagnahmen", seize_count = "Wie viele?", seized = "Beschlagnahmt: {1} x{2}.", seized_target = "Ein Polizist hat beschlagnahmt: {1} x{2}.",
  weapon = "Waffe", ammo = "{1} {1|Schuss|Schuss}", cash = "Bargeld", dirty = "Schwarzgeld", too_heavy = "Zu schwer für dich.",
  -- Bußgeld
  fine_title = "Bußgeld: {1}", fine_custom = "Anderer Betrag", fine_amount = "Betrag", fine_reason = "Grund",
  fine_sent = "Bußgeld von {1} $ für {2}.", fine_paid = "Du hast ein Bußgeld von {1} $ bekommen ({2}).", fine_no_money = "Nicht genug Geld auf der Bank: das Bußgeld ist nicht bezahlt.",
  -- Gefängnis
  jail_minutes = "Minuten", jail_reason = "Grund", jail_grade = "Dein Rang ist zu niedrig.",
  jailed = "{1} kommt für {2} min ins Gefängnis.", you_jailed = "Gefängnis: {1} min ({2}).", jail_left = "Gefängnis: {1}", released = "Du bist frei.",
  jail_back = "Du darfst das Gefängnis nicht verlassen.", not_jailed = "Diese Person ist nicht im Gefängnis.", unjail_done = "{1} ist entlassen.",
  unjail_help = "Einen Gefangenen entlassen", jail_help = "Einen Spieler ins Gefängnis schicken",
  -- Ausweis, Lizenzen, Fahrzeuge
  card_title = "Ausweis", card_born = "Geboren", card_citizen = "Bürger-Nr.", card_job = "Job",
  no_licenses = "Keine Lizenz.", license_revoke = "Entziehen: {1}?", license_revoked = "Lizenz entzogen: {1}.", license_revoked_target = "Ein Polizist hat dir die Lizenz entzogen: {1}.",
  veh_info = "Kennzeichen {1} — {2} — Halter: {3}.", veh_unknown = "unbekannt", veh_none = "niemand (nicht zugelassen)",
  unlocking = "Schloss wird aufgebrochen...", unlocked = "Fahrzeug geöffnet.",
  -- Objekte
  place = "Aufstellen: {1}", remove_obj = "Das nächste Objekt zurücknehmen", placed = "Objekt aufgestellt.", removed = "Objekt zurückgenommen.", no_object = "Kein Polizeiobjekt in der Nähe.", too_many = "Du hast zu viele Objekte aufgestellt ({1}).", too_far = "Zu weit weg.",
  -- Orte
  cloakroom = "Umkleide", cloakroom_help = "[E] Umkleide",
  duty_on = "Dienst antreten", duty_off = "Dienst beenden", now_on_duty = "Du bist im Dienst.", now_off_duty = "Du bist nicht im Dienst.",
  uniform = "Dienstuniform", civilian = "Zivilkleidung",
  armory = "Waffenkammer", armory_help = "[E] Waffenkammer", take = "Nehmen", give_back = "Alle Dienstwaffen zurückgeben", vest = "Schutzweste", stash = "Lager der Wache",
  weapon_taken = "Waffe genommen.", weapons_back = "Dienstwaffen zurückgegeben.", vest_on = "Weste angelegt.",
  need_cuffs = "Du brauchst Handschellen (Waffenkammer).", equipment_taken = "Genommen: es ist in deinem Inventar.", badge = "Deine Dienstmarke", badge_taken = "Deine Dienstmarke ist in deinem Inventar.",
  garage = "Fahrzeuge", garage_help = "[E] Fahrzeuge", store = "Fahrzeug einparken", spot_taken = "Der Platz ist belegt.", spawned = "Fahrzeug ausgeparkt: {1}.", stored = "Fahrzeug eingeparkt.", nothing_to_store = "Kein Dienstfahrzeug in der Nähe.", spawn_failed = "Das Fahrzeug konnte nicht ausgeparkt werden: {1}",
  off_duty = "Du bist nicht im Dienst.",
  -- Schüsse
  shots_title = "Schüsse", shots_text = "Hier in der Nähe wurden Schüsse gehört.",
}

-- Die Namen aus der Config, nach ihrem englischen Namen.
Labels = Labels or {}

Labels.de = {
  ["Speeding"] = "Geschwindigkeitsüberschreitung", ["Running a red light"] = "Rotlichtverstoß", ["Dangerous driving"] = "Gefährliches Fahren",
  ["Driving without a license"] = "Fahren ohne Führerschein", ["Insult to an officer"] = "Beamtenbeleidigung", ["Carrying a weapon without a license"] = "Waffenbesitz ohne Lizenz",
  ["Cone"] = "Kegel", ["Barrier"] = "Absperrung", ["Police barrier"] = "Polizeiabsperrung", ["Road works sign"] = "Baustellenschild",
  ["Nightstick"] = "Schlagstock", ["Flashlight"] = "Taschenlampe", ["Taser"] = "Taser", ["Combat pistol"] = "Kampfpistole", ["Pump shotgun"] = "Pump-Schrotflinte",
  ["Carbine rifle"] = "Karabiner", ["Cruiser"] = "Streifenwagen", ["Buffalo"] = "Buffalo", ["Interceptor"] = "Interceptor", ["Motorbike"] = "Motorrad",
  ["Transport van"] = "Gefangenentransporter", ["Police station"] = "Polizeiwache",
}
