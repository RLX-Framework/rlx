-- RLX Shops: the shops. Add as many as you want.
--
-- Each shop: a name, a blip, one or more counters (coords), and
-- items (RLX item + price). Optional: "job" (only this job: police armory...),
-- "license", "mode = 'sell'" (the shop buys from players: a pawn shop),
-- "society" (a company account receives the money, or pays it in "sell" mode),
-- "stock" on an item. Everything a shop can do: RLX.RegisterShop in the RLX README.

ShopsConfig = {
  -- Payment methods offered (RLX accounts).
  payment = { "money", "bank" },
  -- Max quantity per purchase.
  maxPerPurchase = 50,
}

local SUPERETTE = {
  { name = "bread", price = 5 },
  { name = "water", price = 3 },
  { name = "bandage", price = 25 },
  { name = "phone", price = 450 },
}

local LIQUOR = {
  { name = "water", price = 3 },
  { name = "bread", price = 6 },
}

local HARDWARE = {
  { name = "repairkit", price = 180 },
  { name = "lockpick", price = 75 },
  { name = "jerrycan", price = 120 },
}

-- Every shop of the base map (counters). Wrong place on your map? Move it in
-- game with /movepoint, or change the coords here.
Shops = {
  {
    id = "superette",
    label = "24/7",
    blip = { sprite = 52, color = 2 },
    items = SUPERETTE,
    coords = {
      { x = 25.74, y = -1345.6, z = 29.5 },      -- Innocence Blvd, Strawberry
      { x = 373.88, y = 325.9, z = 103.57 },     -- Clinton Avenue, Downtown Vinewood
      { x = 2557.46, y = 382.28, z = 108.62 },   -- Palomino Freeway
      { x = -3038.94, y = 585.95, z = 7.91 },    -- Ineseno Road, Chumash
      { x = -3241.93, y = 1001.46, z = 12.83 },  -- Barbareno Road, Chumash
      { x = 547.43, y = 2671.71, z = 42.16 },    -- Route 68, Harmony
      { x = 1961.46, y = 3740.67, z = 32.34 },   -- Alhambra Drive, Sandy Shores
      { x = 2678.92, y = 3280.67, z = 55.24 },   -- Senora Freeway
      { x = 1729.22, y = 6414.13, z = 35.04 },   -- Great Ocean Highway, Paleto
    },
  },
  {
    id = "ltd",
    label = "LTD Gasoline",
    blip = { sprite = 52, color = 2 },
    items = SUPERETTE,
    coords = {
      { x = -48.52, y = -1757.51, z = 29.42 },   -- Grove Street, Davis
      { x = 1163.37, y = -323.8, z = 69.21 },    -- Mirror Park
      { x = -707.5, y = -914.26, z = 19.22 },    -- Little Seoul
      { x = -1820.52, y = 792.52, z = 138.12 },  -- Banham Canyon
      { x = 1698.39, y = 4924.4, z = 42.06 },    -- Grapeseed
    },
  },
  {
    id = "liquor",
    label = "Rob's Liquor",
    blip = { sprite = 52, color = 2 },
    items = LIQUOR,
    coords = {
      { x = 1135.81, y = -982.28, z = 46.42 },   -- El Rancho Blvd, Murrieta Heights
      { x = -1222.92, y = -906.98, z = 12.33 },  -- San Andreas Avenue, Vespucci Canals
      { x = -1487.55, y = -379.11, z = 40.16 },  -- Prosperity Street, Morningwood
      { x = -2968.24, y = 390.91, z = 15.04 },   -- Great Ocean Highway, Banham Canyon
      { x = 1166.02, y = 2708.93, z = 38.16 },   -- Route 68, Harmony
      { x = 1392.56, y = 3604.68, z = 34.98 },   -- Ace Liquor, Sandy Shores
    },
  },
  {
    id = "hardware",
    label = { en = "Hardware store", fr = "Quincaillerie" },
    blip = { sprite = 402, color = 47 },
    items = HARDWARE,
    coords = {
      { x = 45.68, y = -1749.04, z = 29.61 },    -- Mega Mall, Davis
      { x = 2747.71, y = 3473.04, z = 55.67 },   -- You Tool, Senora Freeway
      { x = -421.83, y = 6136.13, z = 31.88 },   -- Paleto Bay
    },
  },
  {
    -- Gun store: weapons (weapon = GTA name without "WEAPON_", free ammo)
    -- and ammo for a weapon you already have (ammoFor). license: permit required.
    id = "ammunation",
    label = "Ammu-Nation",
    blip = { sprite = 110, color = 1 },
    license = "weapon",
    items = {
      { weapon = "pistol", label = { en = "Pistol", fr = "Pistolet" }, price = 2500, ammo = 24 },
      { weapon = "combatpistol", label = { en = "Combat pistol", fr = "Pistolet de combat" }, price = 3800, ammo = 24 },
      { weapon = "pumpshotgun", label = { en = "Pump shotgun", fr = "Fusil à pompe" }, price = 7500, ammo = 16 },
      { weapon = "knife", label = { en = "Knife", fr = "Couteau" }, price = 250, ammo = 0 },
      { weapon = "bat", label = { en = "Baseball bat", fr = "Batte de baseball" }, price = 120, ammo = 0 },
      { weapon = "flashlight", label = { en = "Flashlight", fr = "Lampe torche" }, price = 90, ammo = 0 },
      { name = "armor_vest", price = 1500 },
      { ammoFor = "pistol", label = { en = "Ammo: pistol (×24)", fr = "Munitions : pistolet (×24)" }, price = 120, count = 24 },
      { ammoFor = "combatpistol", label = { en = "Ammo: combat pistol (×24)", fr = "Munitions : pistolet de combat (×24)" }, price = 140, count = 24 },
      { ammoFor = "pumpshotgun", label = { en = "Shells (×16)", fr = "Cartouches (×16)" }, price = 220, count = 16 },
    },
    coords = {
      { x = 22.0, y = -1107.2, z = 29.8 }, { x = 252.3, y = -50.0, z = 69.9 }, { x = 842.4, y = -1033.4, z = 28.2 },
      { x = -662.1, y = -935.3, z = 21.8 }, { x = -1305.9, y = -394.5, z = 36.7 }, { x = -1117.5, y = 2698.6, z = 18.5 },
      { x = 2567.6, y = 294.3, z = 108.7 }, { x = -330.2, y = 6083.8, z = 31.4 }, { x = 1693.4, y = 3759.5, z = 33.7 },
      { x = 810.2, y = -2157.3, z = 29.6 },
    },
  },
  {
    id = "mecano_shop",
    label = { en = "Mechanic supplies", fr = "Fournitures mécaniques" },
    blip = { sprite = 402, color = 47 },
    job = "mechanic",
    items = {
      { name = "repairkit", price = 150 },
      { name = "lockpick", price = 60 },
    },
    coords = {
      { x = -347.4, y = -133.6, z = 39.0 },     -- Burton
    },
  },
  {
    -- A shop that buys from players (mode = "sell"): they are paid in cash.
    id = "pawnshop",
    label = { en = "Pawn shop", fr = "Prêteur sur gages" },
    blip = { sprite = 431, color = 5 },
    mode = "sell",
    accounts = { "money" },
    items = {
      { name = "phone", price = 150 },
      { name = "radio", price = 90 },
      { name = "lockpick", price = 20 },
      { name = "repairkit", price = 60 },
      { name = "jerrycan", price = 40 },
    },
    coords = {
      { x = 182.8, y = -1319.4, z = 29.3 },     -- Strawberry Avenue
    },
  },
}

-- Labels written { en = "...", fr = "..." } become the server's language (Config.Locale of rlx).
RLX.Localize(Shops)
