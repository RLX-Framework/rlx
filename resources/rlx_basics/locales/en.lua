-- RLX Basics: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  eating = "You eat.", drinking = "You drink.", bandage_progress = "Bandage...", bandage_done = "Bandage applied.",
  repair_progress = "Repairing...", repaired = "Vehicle repaired.", no_vehicle_near = "No vehicle to repair nearby.",
  card_title = "ID card · San Andreas", card_born = "Born on", card_sex = "Sex", card_female = "Female", card_male = "Male",
  card_height = "Height", card_citizen = "Citizen no.", card_shown = "You show your ID card.",
  shop = "Vending machine", shop_help = "[E] Vending machine", shop_cash = "Cash: {1} $", how_many = "How many?", quantity = "Quantity",
  too_heavy = "You cannot carry all that.", no_money = "Not enough money.", bought = "Bought: {1} × {2} for {3} $",
  pay_help = "Give cash to a nearby player", bad_player = "Invalid player.", bad_amount = "Invalid amount.",
  too_far = "This player is too far.", paid = "You gave {1} $ to {2}.", got_paid = "{1} gave you {2} $.",
  repair = "Repair the vehicle", repair_desc = "The closest vehicle.",
  impound = "Impound", impound_desc = "The closest (empty) vehicle.", occupied = "Someone is in this vehicle.",
  impounding = "Impound...", impounded = "Vehicle sent to the impound.", impound_failed = "This vehicle cannot be moved.",
  screendemo_help = "Example screen: on the wall you look at (off: remove it)", screendemo_on = "Screen placed (kept across restarts).", screendemo_off = "Screen removed.", screendemo_nowall = "Look at a wall within 25 m.",
  guidedemo_help = "Example NPC to talk to, in front of you (off: remove it)", guidedemo_on = "The guide is here (kept across restarts). Aim at him (Alt) > Talk.", guidedemo_off = "Guide removed.", guidedemo_nowhere = "You are not in game.",
  guide_name = "Guide", guide_talk = "Talk", guide_hello = "Hey! I'm here to show you what RLX can do. What do you feel like?",
  guide_race = "A race on foot!", guide_tour = "Show me around (camera)", guide_notes_opt = "Take notes with me", guide_bye = "Nothing, bye",
  guide_go = "GO", guide_race_done = "FINISHED", guide_race_failed = "Race lost ({1}).",
  guide_tour_done = "Nice view, isn't it?", guide_tour_skipped = "Tour skipped.",
  guide_gift_opt = "Do you have something for me?", guide_gift_text = "The guide gives you 6 scrap metal and 3 duct tape, to craft at his workbench.",
  guide_gift_yes = "Received! Aim at the workbench (Alt) > Craft.", guide_gift_no = "Gift refused.", guide_gift_late = "No answer.",
  plant_label = "Hemp plant", plant_water = "Water", plant_harvest = "Harvest", plant_dig = "Dig it up",
  guide_bench = "Guide's workbench", guide_craft = "Craft", guide_tools = "Tools",
  guide_notes = "Taking notes", guide_notes_done = "Notes taken.", guide_notes_cancelled = "Cancelled.",
  hall_title = "City hall", hall_subtitle = "Lost papers? New ones here.", hall_open = "[E] City hall",
  hall_id = "New ID card", hall_license = "New card: {1}", hall_papers = "Registration papers · {1}",
  hall_done = "Here are your papers.", hall_failed = "Not possible.", vest_putting = "Putting on the vest",
}
