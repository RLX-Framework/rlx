-- RLX Ambulance: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  -- F6
  revive = "Revive", revive_desc = "CPR on the closest unconscious person.",
  heal_small = "Treat a light injury", heal_small_desc = "A bandage: some health back.",
  heal_big = "Treat a serious injury", heal_big_desc = "A medikit: full health.",
  diagnose = "Diagnose", diagnose_desc = "The state of the closest person.",
  put_in = "Put in the vehicle", put_in_desc = "The closest person, in the closest vehicle.",
  take_out = "Take out of the vehicle", take_out_desc = "The closest person gets out.",
  not_dead = "This person is not unconscious.", is_dead = "This person is unconscious: revive them first.",
  need_item = "You need: {1}.", reviving = "CPR...", healing = "Treating...",
  revived = "{1} is back with us.", reward = "Reward: {1} $.", healed_by = "You were treated.", heal_done = "Treatment done.",
  diag_dead = "{1}: unconscious for {2}.", diag_alive = "{1}: health {2} %.", diag_min = "{1} min", diag_sec = "{1} s",
  no_vehicle = "No vehicle close by.", no_seat = "No free seat.", not_in_vehicle = "This person is not in a vehicle.",
  -- Distress
  key_distress = "Call for help (unconscious)",
  hint_distress = "[{1}] Call for help", hint_sent = "Help is called: {1} paramedic(s) on duty.", hint_nobody = "Call sent, but no paramedic is on duty.",
  distress_title = "Unconscious person", distress_text = "{1} needs help.", distress_wait = "Help was already called: wait {1} s.",
  -- Places
  cloakroom = "Cloakroom", cloakroom_help = "[E] Cloakroom",
  duty_on = "Go on duty", duty_off = "Go off duty", now_on_duty = "You are on duty.", now_off_duty = "You are off duty.",
  uniform = "Work uniform", civilian = "Civilian clothes",
  pharmacy = "Pharmacy", pharmacy_help = "[E] Pharmacy", take_item = "Take", have = "you have {1}/{2}", took = "You take {1} x{2}.", too_heavy = "Too heavy.", full = "You already have enough.",
  garage = "Vehicles", garage_help = "[E] Vehicles", store = "Store the vehicle", spot_taken = "The spot is taken.", spawned = "Vehicle out: {1}.", stored = "Vehicle stored.", nothing_to_store = "No service vehicle close by.", spawn_failed = "The vehicle could not come out: {1}",
  reception = "Reception", reception_help = "[E] Get treated", reception_text = "Be treated for {1} $?", reception_ems = "A paramedic is on duty: /ems <message>.", reception_progress = "Treatment...", reception_done = "You were treated.", no_money = "Not enough money.",
  off_duty = "You are not on duty.",
}
