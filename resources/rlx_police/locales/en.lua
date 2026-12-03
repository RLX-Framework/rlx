-- RLX Police: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  -- F6
  cuff = "Cuff / uncuff", cuff_desc = "The closest person.",
  escort = "Escort", escort_desc = "Hold the closest cuffed person (again: let go).",
  put_in = "Put in the vehicle", put_in_desc = "The closest person, in the back of the closest vehicle.",
  take_out = "Take out of the vehicle", take_out_desc = "The closest person gets out.",
  search = "Search", search_desc = "Look through the closest person's pockets and seize.",
  fine = "Fine", fine_desc = "A fine for the closest person.",
  jail = "Send to jail", jail_desc = "Bolingbroke penitentiary.",
  idcard = "Check ID", idcard_desc = "The ID card of the closest person.",
  licenses = "Licenses", licenses_desc = "See and withdraw the closest person's licenses.",
  vehinfo = "Vehicle info", vehinfo_desc = "Plate, model and owner of the closest vehicle.",
  unlock = "Unlock the vehicle", unlock_desc = "Force the closest vehicle's lock.",
  objects = "Road objects", objects_desc = "Place cones and barriers, or take one back.",
  -- Cuffs, escort, vehicle
  now_cuffed = "{1} is cuffed.", now_free = "{1} is uncuffed.", you_cuffed = "You are cuffed.", you_uncuffed = "You are uncuffed.",
  not_cuffed = "This person is not cuffed.", escort_on = "You escort {1}.", escort_off = "You let go of {1}.",
  no_vehicle = "No vehicle close by.", no_seat = "No free seat.", not_in_vehicle = "This person is not in a vehicle.",
  -- Search
  search_ask = "{1} wants to search you.", search_refused = "The person refuses.", search_title = "Search: {1}",
  search_empty = "Nothing to seize.", seize = "Seize", seize_count = "How many?", seized = "Seized: {1} x{2}.", seized_target = "An officer seized: {1} x{2}.",
  weapon = "Weapon", ammo = "{1} rounds", cash = "Cash", dirty = "Dirty money", too_heavy = "Too heavy for you.",
  -- Fine
  fine_title = "Fine: {1}", fine_custom = "Other amount", fine_amount = "Amount", fine_reason = "Reason",
  fine_sent = "Fine of {1} $ for {2}.", fine_paid = "You were fined {1} $ ({2}).", fine_no_money = "Not enough money in the bank: the fine is not paid.",
  -- Jail
  jail_minutes = "Minutes", jail_reason = "Reason", jail_grade = "Your grade is too low.",
  jailed = "{1} goes to jail for {2} min.", you_jailed = "Jail: {1} min ({2}).", jail_left = "Jail: {1}", released = "You are free.",
  jail_back = "You may not leave the prison.", not_jailed = "This person is not in jail.", unjail_done = "{1} is released.",
  unjail_help = "Release a prisoner", jail_help = "Send a player to jail",
  -- ID, licenses, vehicles
  card_title = "ID card", card_born = "Born", card_citizen = "Citizen n°", card_job = "Job",
  no_licenses = "No license.", license_revoke = "Withdraw: {1}?", license_revoked = "License withdrawn: {1}.", license_revoked_target = "An officer withdrew your license: {1}.",
  veh_info = "Plate {1} — {2} — owner: {3}.", veh_unknown = "unknown", veh_none = "nobody (not registered)",
  unlocking = "Forcing the lock...", unlocked = "Vehicle unlocked.",
  -- Objects
  place = "Place: {1}", remove_obj = "Take back the closest object", placed = "Object placed.", removed = "Object taken back.", no_object = "No police object close by.", too_many = "You placed too many objects ({1}).", too_far = "Too far.",
  -- Places
  cloakroom = "Cloakroom", cloakroom_help = "[E] Cloakroom",
  duty_on = "Go on duty", duty_off = "Go off duty", now_on_duty = "You are on duty.", now_off_duty = "You are off duty.",
  uniform = "Work uniform", civilian = "Civilian clothes",
  armory = "Armory", armory_help = "[E] Armory", take = "Take", give_back = "Give back all service weapons", vest = "Bulletproof vest", stash = "Station stash",
  weapon_taken = "Weapon taken.", weapons_back = "Service weapons given back.", vest_on = "Vest on.",
  need_cuffs = "You need handcuffs (armory).", equipment_taken = "Taken: it is in your inventory.", badge = "Your badge", badge_taken = "Your badge is in your inventory.",
  garage = "Vehicles", garage_help = "[E] Vehicles", store = "Store the vehicle", spot_taken = "The spot is taken.", spawned = "Vehicle out: {1}.", stored = "Vehicle stored.", nothing_to_store = "No service vehicle close by.", spawn_failed = "The vehicle could not come out: {1}",
  off_duty = "You are not on duty.",
  -- Gunshots
  shots_title = "Gunshots", shots_text = "Shots heard around here.",
}
