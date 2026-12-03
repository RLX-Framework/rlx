-- RLX: starting items.
--
-- weight: in grams. unique: each copy is separate (no stack),
-- useful for items with metadata (papers, keys, numbered weapons).
-- usable: the item can be used (a resource must have registered it
-- with RLX.RegisterUsableItem, otherwise nothing happens).
-- close: the inventory closes when it is used.
--
-- Another resource can add some while running:
--   RLX.RegisterItem("donut", { label = "Donut", weight = 120, usable = true })

Items = {
  bread    = { label = { en = "Bread", fr = "Pain" }, weight = 250, usable = true, close = true, description = { en = "Fills you up.", fr = "Ça cale." } },
  water    = { label = { en = "Water", fr = "Eau" }, weight = 500, usable = true, close = true, description = { en = "A bottle of water.", fr = "Une bouteille d'eau." } },
  bandage  = { label = "Bandage",    weight = 100, usable = true, close = true },
  phone    = { label = { en = "Phone", fr = "Téléphone" }, weight = 190, unique = true },
  id_card  = { label = { en = "ID card", fr = "Carte d'identité" }, weight = 10, unique = true, usable = true, close = true, description = { en = "Show it to the closest person.", fr = "La montrer à la personne la plus proche." } },
  radio    = { label = "Radio",      weight = 300, unique = true, usable = true, close = true, description = { en = "Frequencies: /radio <number>.", fr = "Fréquences : /radio <numéro>." } },
  jerrycan = { label = { en = "Jerry can", fr = "Jerrican" }, weight = 4000, usable = true, close = true, description = { en = "20 litres of fuel for the closest vehicle.", fr = "20 litres d'essence pour le véhicule le plus proche." } },
  lockpick = { label = { en = "Lockpick", fr = "Crochet" }, weight = 80 },
  repairkit = { label = { en = "Repair kit", fr = "Kit de réparation" }, weight = 2500, usable = true, close = true },
  -- Used by rlx_ambulance (revive, serious injuries).
  medikit  = { label = { en = "Medikit", fr = "Trousse de soins" }, weight = 600, description = { en = "For paramedics: revive, treat serious injuries.", fr = "Pour les ambulanciers : réanimer, soigner une blessure grave." } },
  -- Money carried (Config.Accounts "item"): 1 item = 1 $, no weight.
  cash        = { label = { en = "Cash", fr = "Billets" }, weight = 0, icon = "cash",
    description = { en = "Banknotes. Your cash balance is what you carry.", fr = "Des billets. Votre liquide, c'est ce que vous portez." } },
  dirty_money = { label = { en = "Dirty money", fr = "Argent sale" }, weight = 0, icon = "cash",
    description = { en = "Marked banknotes: no bank takes them.", fr = "Des billets marqués : aucune banque ne les prend." } },
  -- Objects of real life (RLX core): each copy names what it opens or pays with.
  car_key   = { label = { en = "Car key", fr = "Clé de voiture" }, weight = 20, unique = true, usable = true, icon = "key",
    description = { en = "Use it near the vehicle: lock / unlock.", fr = "À utiliser près du véhicule : verrouiller / déverrouiller." } },
  house_key = { label = { en = "House key", fr = "Clé de logement" }, weight = 20, unique = true, icon = "key" },
  license_card = { label = { en = "License", fr = "Permis" }, weight = 5, unique = true, usable = true, close = true, icon = "idcard",
    description = { en = "Show it to the closest person.", fr = "Le montrer à la personne la plus proche." } },
  vehicle_papers = { label = { en = "Registration papers", fr = "Carte grise" }, weight = 10, unique = true, usable = true, close = true, icon = "document",
    description = { en = "Show it to the closest person.", fr = "La montrer à la personne la plus proche." } },
  badge = { label = { en = "Badge", fr = "Insigne" }, weight = 60, unique = true, usable = true, close = true, icon = "shield",
    description = { en = "Show it to the closest person.", fr = "Le montrer à la personne la plus proche." } },
  handcuffs = { label = { en = "Handcuffs", fr = "Menottes" }, weight = 400, icon = "cuffs",
    description = { en = "Needed to cuff someone.", fr = "Nécessaires pour menotter quelqu'un." } },
  armor_vest = { label = { en = "Bulletproof vest", fr = "Gilet pare-balles" }, weight = 3000, usable = true, close = true, icon = "shield",
    description = { en = "Put it on: full armor.", fr = "L'enfiler : protection complète." } },
  bank_card = { label = { en = "Bank card", fr = "Carte bancaire" }, weight = 5, unique = true, icon = "idcard",
    description = { en = "For the ATMs. Only its holder can use it.", fr = "Pour les distributeurs. Seul son titulaire peut s'en servir." } },
}
