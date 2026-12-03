-- RLX Billing: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  title = "My bills", none = "No bill to pay.", from = "From {1}",
  pay_title = "Pay this bill?", pay_text = "{1}: ${2} to {3}",
  paid = "Bill paid: ${1}.", received_bill = "New bill from {1}: ${2} ({3}). /bills to pay.",
  sent = "Bill sent to {1}: ${2}.", bill_paid = "{1} paid your bill of ${2}.",
  no_money = "Not enough money in the bank.", cannot_bill = "You must be on duty in a company to bill.",
  too_far = "The customer is too far.", invalid = "Invalid amount.", self = "You cannot bill yourself.",
  default_label = "Bill",
  action_label = "Bill", action_desc = "Send a bill to the nearest person.", field_amount = "Amount", field_label = "Reason", log_paid = "Bill paid", bill_help = "Bill a customer (on duty in a company)", system = "System", bills_help = "See and pay your bills",
}
