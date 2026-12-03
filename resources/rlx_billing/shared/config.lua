-- RLX Billing: bills.
--   /bill <player> <amount> [reason]: an employee on duty bills for
--     their company (job with society = true); the money goes to the account of
--     the company.
--   /bills: your bills to pay (paid from the bank).
-- Other resources (server): lsmp.call("rlx_billing:send", target, amount, reason, society)

BillingConfig = {
  -- Individuals (without a company) can bill too: the money goes to their bank.
  allowPersonal = false,
  -- Max distance between the one who bills and the customer.
  distance = 5.0,
  maxAmount = 1000000,
  -- Account that pays the bills.
  account = "bank",
}

