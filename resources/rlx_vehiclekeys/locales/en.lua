-- RLX Vehicle Keys: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  locked = "Vehicle locked.", unlocked = "Vehicle unlocked.", no_keys = "You don't have the keys.",
  none = "None of your vehicles in range.", trunk_locked = "The vehicle is locked.",
  gave = "You give the key of {1} to {2}.", got = "{1} gives you the key of {2}.", too_far = "Its vehicle is too far.",
  need_vehicle = "Be in a vehicle you have the key of, or next to it.", lockpicking = "Lockpicking...", picked = "Lock picked.",
  pick_failed = "Failed.", pick_broke = "The lockpick broke.", not_locked = "This vehicle is not locked.",
  target_lock = "Lock / unlock", target_pick = "Pick the lock", give_help = "Give the key of your vehicle to the closest player",
}
