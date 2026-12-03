-- RLX Doorlock: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  lock = "Lock the door", unlock = "Unlock the door", locked = "Door locked.", unlocked = "Door unlocked.",
  state_locked = "~r~Locked", state_open = "~g~Open", no_key = "You don't have the key to this door.",
  lockpicking = "Lockpicking...", picked = "Lock picked.", pick_failed = "Failed.", pick_broke = "The lockpick broke.", not_locked = "This door is not locked.",
  target_pick = "Pick the lock", perm = "Create and remove lockable doors",
  create_help = "Create a lockable door (aim at it)", remove_help = "Remove the closest lockable door", list_help = "List the lockable doors",
  aim = "Aim at a door (two for double doors).", hint_pick = "Pick the door", hint_done = "Finish", hint_cancel = "Cancel",
  not_door = "That is not a door (no object aimed at).", picked_door = "Door {1} picked.", cancelled = "Creation cancelled.",
  form_title = "New door", form_label = "Name", form_job = "Jobs or gangs (comma separated)", form_item = "Item that opens it (optional)",
  form_locked = "On start", opt_locked = "Locked", opt_open = "Open", form_autolock = "Locks again by itself (seconds, 0: no)",
  created = "Door \"{1}\" created.", removed = "Door \"{1}\" removed.", none_near = "No door created in game within 3 m.",
  config_door = "This door comes from the config: remove it from shared/config.lua.", list = "{1} door(s): {2}", refused = "Refused: {1}",
}
