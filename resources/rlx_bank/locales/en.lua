-- RLX Bank: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  bank = "Bank", atm = "ATM",
  open_bank = "[E] Bank", open_atm = "[E] ATM",
  balance = "Balance", cash = "Cash",
  deposit = "Deposit", withdraw = "Withdraw", transfer = "Transfer",
  amount = "Amount", citizenid = "Recipient's citizen ID", reason = "Reason",
  deposited = "Deposited: ${1}.", withdrawn = "Withdrawn: ${1}.",
  transferred = "Sent ${1} to {2}.", received = "Transfer received: ${1} from {2}.",
  no_money = "Not enough money.", unknown = "Recipient not found.", self = "You cannot transfer to yourself.",
  fee = "Fee: ${1}",
  statement = "Statement", statement_empty = "No movement yet.", statement_line = "{1} · balance ${2}",
  log_transfer = "Transfer",
  iban_field = "Recipient's account number (IBAN)", your_iban = "Your account: {1}",
  confirm_transfer = "Send ${1} to {2}?\n{3}",
  card_order = "Order a bank card", card_order_help = "A lost or stolen card stops working.",
  card_confirm = "A new card? Your old cards stop working.", card_confirm_price = "A new card for ${1}? Your old cards stop working.",
  card_done = "Here is your new bank card.",
}
