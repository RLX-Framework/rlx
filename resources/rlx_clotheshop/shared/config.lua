-- RLX Clothe Shop: clothes, barbers, masks and wardrobe.
-- The editor is rlx_skin's (RLX.OpenSkinMenu), limited to the shop's
-- categories; you pay for what you changed, or nothing if you cancel.

ClotheShops = {
  {
    id = "clothes", label = { en = "Clothing store", fr = "Magasin de vêtements" }, categories = { "clothes", "props" },
    pricePerItem = 60, wardrobe = true, blip = { sprite = 73, color = 47 },
    coords = {
      { x = 72.3, y = -1399.1, z = 29.4 }, { x = -703.8, y = -152.3, z = 37.4 }, { x = -167.9, y = -299.0, z = 39.7 },
      { x = 428.7, y = -800.1, z = 29.5 }, { x = -829.4, y = -1073.7, z = 11.3 }, { x = -1447.8, y = -242.5, z = 49.8 },
      { x = 11.6, y = 6514.2, z = 31.9 }, { x = 123.6, y = -219.4, z = 54.6 }, { x = 1696.3, y = 4829.3, z = 42.1 },
      { x = 618.1, y = 2759.6, z = 42.1 }, { x = 1190.6, y = 2713.4, z = 38.2 }, { x = -1193.4, y = -772.3, z = 17.3 },
      { x = -3172.5, y = 1048.1, z = 20.9 }, { x = -1108.4, y = 2708.9, z = 19.1 },
    },
  },
  {
    id = "barber", label = { en = "Barber", fr = "Coiffeur" }, categories = { "hair", "overlays" },
    pricePerItem = 40, blip = { sprite = 71, color = 51 },
    coords = {
      { x = -814.3, y = -183.8, z = 37.6 }, { x = 136.8, y = -1708.4, z = 29.3 }, { x = -1282.6, y = -1116.8, z = 7.0 },
      { x = 1931.5, y = 3729.7, z = 32.8 }, { x = 1212.8, y = -472.9, z = 66.2 }, { x = -32.9, y = -152.3, z = 57.1 },
      { x = -278.1, y = 6228.5, z = 31.7 },
    },
  },
  {
    id = "masks", label = { en = "Masks", fr = "Masques" }, categories = { "clothes" },
    pricePerItem = 120, blip = { sprite = 362, color = 2 },
    coords = { { x = -1338.1, y = -1278.2, z = 4.9 } },
  },
}

ClotheConfig = {
  -- Accepted accounts, in the order tried.
  payment = { "money", "bank" },
  -- Outfits saved per character.
  maxOutfits = 10,
}

-- Labels written { en = "...", fr = "..." } become the server's language (Config.Locale of rlx).
RLX.Localize(ClotheShops)
