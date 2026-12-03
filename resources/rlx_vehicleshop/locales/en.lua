-- RLX Vehicle Shop: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  open = "[E] Car dealer",
  category = "Category", buy = "Buy", payment = "Payment",
  confirm_title = "Buy this vehicle?", confirm_text = "{1} for ${2}.",
  no_money = "Not enough money.", no_license = "You need a license to buy a vehicle.",
  bought = "{1} bought: plate {2}.", delivered = "{1} bought (plate {2}): the spot is taken, it is waiting at the garage.",
  failed = "Purchase failed: {1}", log_bought = "Vehicle bought",
}
