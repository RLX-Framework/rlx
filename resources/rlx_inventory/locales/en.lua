-- RLX Inventory: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  inv_title = "Inventory",
  inv_use = "Use",
  inv_give = "Give",
  inv_close = "Close",
  inv_ground = "Ground",
  inv_weight = "{1} / {2} kg",
  inv_empty = "Your inventory is empty.",
  inv_count = "Amount",
  inv_deposit = "Store",
  inv_take = "Take",
  stash_empty = "This storage is empty.",
  nobody_near = "Nobody near you.", inv_help = "Open the inventory",
  inv_in_hand = "In hand", inv_rounds = "{1} rounds", inv_condition = "Condition {1} %", inv_serial = "No. {1}",
  inv_owner = "Registered: {1}", inv_attachments = "{1} attachment(s)",
  inv_split = "Split", inv_drop = "Drop", inv_take_all = "Take all", inv_give_money = "Give cash (the amount typed)",
  inv_magazine = "Magazine", inv_spare = "Spare", inv_state = "Condition", inv_serial_k = "Serial no.", inv_attach_k = "Attachments", inv_weight_k = "Weight",
  inv_tips = "Empty amount = the whole stack. Drag to the ground: drop. On Use or Give: that action. Right click: more actions.",
}
