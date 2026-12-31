-- RLX Properties: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  door = "[E] {1}", door_inside = "[E] Door",
  for_sale = "For sale: {1}", blip_owned = "Home: {1}",
  buy = "Buy", buy_confirm = "Buy {1} for ${2}?", visit = "Visit", enter = "Enter", ring = "Ring the bell",
  lock = "Lock the door", unlock = "Unlock the door", raid = "Force the door",
  leave = "Leave", stash = "Storage", wardrobe = "Wardrobe", manage = "Manage",
  keys = "Keys", give_key = "Give a key to the closest person", remove_key = "Take back: {1}", no_keys = "Nobody else has a key.",
  sell = "Sell back for ${1}", sell_confirm = "Sell {1} for ${2}? Its keys are taken back.",
  bought = "{1} is yours.", sold = "Sold for ${1}.",
  key_given = "{1} now has a key.", key_got = "You got a key of {1}.", key_removed = "Key taken back.",
  nobody_near = "Nobody close to you.", nobody_home = "Nobody opens.",
  ring_title = "Doorbell", ring_text = "{1} rings at the door.", ring_refused = "Nobody opens.",
  locked = "Door locked.", unlocked = "Door unlocked.", raiding = "Forcing the door",
  -- Staff
  admin_title = "Properties", admin_create = "Create a property here", admin_list = "All properties ({1})",
  admin_label = "Name", admin_interior = "Interior", admin_price = "Price", admin_id = "Id (empty: automatic)",
  admin_created = "Property {1} created.", admin_delete = "Delete", admin_delete_confirm = "Delete {1}? Its owner loses it.",
  admin_deleted = "Property deleted.", admin_owner = "Set the owner (citizen ID, empty: nobody)", admin_goto = "Go to the door",
  admin_move = "Move the door here", admin_moved = "Door moved.", admin_help = "Manage the properties (staff)",
  owner_none = "For sale", owner_of = "Owner: {1}",
  no_money = "Not enough money in the bank.",
  key_copy = "Make a copy of the key", key_copy_help = "A new key, in your inventory: give it to whoever you want.", key_copied = "Copy made: the key is in your inventory.",
  locks = "Change the locks", locks_help = "Every key made before opens nothing any more. You get the new key.",
  locks_confirm = "Change the locks for ${1}? Every other key stops working.", locks_done = "Locks changed: here is the new key.",
  no_room = "No room in your inventory for the new key.",
  locksmith = "Call a locksmith (lost keys)",
}
