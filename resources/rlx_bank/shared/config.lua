-- RLX Bank: banks (counters) and ATMs.
-- Counter: balance, deposit, withdrawal, transfer. ATM: balance, withdrawal, deposit.

BankConfig = {
  -- Transfer fee, in percent (0 = free), and the company that receives it (nil: nobody).
  transferFeePercent = 0,
  feeSociety = nil,
  -- Lines shown by "Statement" (the last movements of the bank account).
  statementLines = 15,
  -- ATMs read a bank card (item bank_card, RLX banking module): only its holder uses it.
  atmNeedsCard = true,
  -- A new card at the counter (the old ones stop working), paid from the bank account.
  cardPrice = 25,
  -- Max amount of one operation.
  maxAmount = 10000000,
  -- ATM models of the map: every ATM works with Alt (rlx_target). {}: only the ATMs listed below.
  atmModels = { "prop_atm_01", "prop_atm_02", "prop_atm_03", "prop_fleeca_atm" },
}

Banks = {
  { x = 150.27, y = -1040.20, z = 29.37 },   -- Fleeca, Legion Square
  { x = -1212.98, y = -330.84, z = 37.78 },  -- Fleeca, Rockford Hills
  { x = -2962.58, y = 482.62, z = 15.70 },   -- Fleeca, Great Ocean Highway
  { x = 314.18, y = -278.62, z = 54.17 },    -- Fleeca, Hawick
  { x = -351.53, y = -49.52, z = 49.04 },    -- Fleeca, Burton
  { x = 1175.06, y = 2706.64, z = 38.09 },   -- Fleeca, Route 68
  { x = -112.20, y = 6469.29, z = 31.62 },   -- Blaine County Savings, Paleto
  { x = 241.73, y = 220.71, z = 106.29 },    -- Pacific Standard
}

ATMs = {
  { x = 147.47, y = -1036.22, z = 29.34 },
  { x = 145.84, y = -1035.63, z = 29.34 },
}

