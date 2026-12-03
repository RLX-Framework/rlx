-- RLX Society: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  open = "[E] Manage the company", open_stash = "[E] Company storage", stash = "Company storage",
  title = "Company", balance = "Balance", deposit = "Deposit", withdraw = "Withdraw",
  employees = "Employees", hire = "Hire the nearest player", amount = "Amount",
  promote = "Promote", demote = "Demote", fire = "Fire", online = "in town", offline = "away",
  not_boss = "You are not a boss.", nobody = "Nobody near you.", already = "This person already works here.",
  offer_title = "Job offer", offer_text = "{1} offers you a position: {2} ({3}).",
  hired = "{1} joined the company.", refused = "Offer refused.", welcome = "Welcome to {1}!",
  promoted = "{1} is now {2}.", fired = "{1} has been fired.", cannot = "Not possible for this grade.",
  deposited = "Deposited: ${1}.", withdrawn = "Withdrawn: ${1}.", no_money = "Not enough money.", log_deposit = "Deposit", log_withdraw = "Withdrawal", log_employee = "Employee: {1}", company_help = "Manage your company (bosses)",
  transfer = "Transfer", iban_field = "Recipient's account number (IBAN)", company_iban = "Company account: {1}",
  confirm_transfer = "Send ${1} to {2}?\n{3}", transferred = "Sent ${1} to {2}.", amount_label = "Amount",
  log_hire = "Hiring", statement = "Statement", statement_empty = "No movement yet.", statement_line = "{1} · balance ${2}",
}
