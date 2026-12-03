-- RLX Vehicle Shop: dealerships and catalogue.
--
-- A dealership: a point (the salesman), a spot where the bought vehicle
-- appears, a garage where it is stored if the spot is taken, and the
-- categories it sells. The bought vehicle is an RLX owned
-- vehicle: it is stored and taken out at the rlx_garage garages.

VehicleShopConfig = {
  -- Accounts accepted for payment, in menu order.
  payment = { "bank", "money" },
  -- License required to buy (RLX licenses module), or nil.
  license = nil,
}

VehicleShops = {
  {
    id = "pdm", label = { en = "Premium Deluxe dealership", fr = "Concession Premium Deluxe" },
    point = { x = -56.7, y = -1098.8, z = 26.42 },
    -- Parking spots, tried in order (the first free one).
    spawns = {
      { x = -56.79, y = -1109.85, z = 26.43, heading = 71.5 },
      { x = -50.66, y = -1113.37, z = 26.43, heading = 71.5 },
      { x = -44.38, y = -1116.53, z = 26.43, heading = 71.5 },
    },
    garage = "pillbox",
    categories = { "compacts", "sedans", "suvs", "sports", "super", "motorcycles" },
    blip = { sprite = 326, color = 3 },
    -- The sales money goes to this company (societies module), or nil.
    society = nil,
    -- (The shop interior is loaded by rlx_ipl: entry "simeon".)
  },
}

Categories = {
  compacts = { en = "Compacts", fr = "Compactes" }, sedans = { en = "Sedans", fr = "Berlines" }, suvs = "SUV",
  sports = { en = "Sports", fr = "Sportives" }, super = "Supercars", motorcycles = { en = "Motorcycles", fr = "Motos" },
}

-- model: GTA model name; label: displayed; price: in $.
Catalog = {
  { model = "blista",   label = "Blista",        price = 12000,  category = "compacts" },
  { model = "brioso",   label = "Brioso R/A",    price = 15000,  category = "compacts" },
  { model = "issi2",    label = "Issi",          price = 13000,  category = "compacts" },
  { model = "panto",    label = "Panto",         price = 9000,   category = "compacts" },
  { model = "asea",     label = "Asea",          price = 14000,  category = "sedans" },
  { model = "fugitive", label = "Fugitive",      price = 24000,  category = "sedans" },
  { model = "tailgater",label = "Tailgater",     price = 30000,  category = "sedans" },
  { model = "schafter2",label = "Schafter",      price = 42000,  category = "sedans" },
  { model = "baller",   label = "Baller",        price = 55000,  category = "suvs" },
  { model = "granger",  label = "Granger",       price = 48000,  category = "suvs" },
  { model = "huntley",  label = "Huntley S",     price = 62000,  category = "suvs" },
  { model = "sultan",   label = "Sultan",        price = 38000,  category = "sports" },
  { model = "elegy2",   label = "Elegy RH8",     price = 95000,  category = "sports" },
  { model = "comet2",   label = "Comet",         price = 110000, category = "sports" },
  { model = "carbonizzare", label = "Carbonizzare", price = 135000, category = "sports" },
  { model = "adder",    label = "Adder",         price = 750000, category = "super" },
  { model = "zentorno", label = "Zentorno",      price = 680000, category = "super" },
  { model = "t20",      label = "T20",           price = 820000, category = "super" },
  { model = "faggio",   label = "Faggio",        price = 3500,   category = "motorcycles" },
  { model = "bati",     label = "Bati 801",      price = 22000,  category = "motorcycles" },
  { model = "sanchez",  label = "Sanchez",       price = 9000,   category = "motorcycles" },
}

-- Labels written { en = "...", fr = "..." } become the server's language (Config.Locale of rlx).
RLX.Localize(VehicleShops); RLX.Localize(Categories)
