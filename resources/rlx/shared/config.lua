-- RLX: general configuration (also sent to players: nothing secret here).
-- The server-only settings (database, webhooks) are in
-- server/config.lua.
--
-- Everything here can also be changed or extended while running by another
-- resource (RLX.RegisterJob, RLX.RegisterItem, hooks, methods of the
-- player...): see README.md.

Config = {}

-- Language of the server: "en" (English), "fr" (Français), "es" (Español),
-- "pt" (Português, Brasil) or "de" (Deutsch). Every bundled resource follows it.
-- Your own texts for any resource: rlx/locales/custom.lua. Missing translations:
-- rlx locales in the server console.
Config.Locale = "en"

---------------------------------------------------------------------------
-- Modules: every part of the core turns off with one line (false).
-- A module that is off does nothing at all: no loop, no data, and its RLX.*
-- functions return nil, "module_disabled:<module>" (README, "Modules").
-- To replace one with your own resource: README, "Replace a part".
-- The screens and gameplay resources (rlx_identity, rlx_ui, rlx_inventory,
-- rlx_hud, rlx_death, rlx_skin, rlx_police...) are separate: remove the ones
-- you do not want from your server.
---------------------------------------------------------------------------

Config.Modules = {
  -- Characters
  inventory = true,      -- the inventory: items, weights, use, give (false: your own inventory)
  weapons = true,        -- weapons: items with a serial number, or a list (Config.Weapons)
  status = true,         -- hunger, thirst, stress... changing over time
  licenses = true,       -- permits and licenses
  documents = true,      -- papers as items: ID card, license cards, registration papers (Config.Documents)
  death = true,          -- death screen timer, respawn at the hospital
  paycheck = true,       -- automatic paychecks
  sleepers = true,       -- a character who leaves stays asleep in the world (Config.Sleepers; needs peds)
  afk = true,            -- time played, away from keyboard (Config.Afk)
  -- Storage
  stashes = true,        -- stashes: companies, trunks, gloveboxes, your own (table rlx_stashes)
  drops = true,          -- items dropped on the ground: a bag (Config.Drops; needs stashes)
  crafting = true,       -- recipes and workbenches
  -- Vehicles, money and homes
  vehicles = true,       -- owned vehicles, garages, persistence, keys and locks (table rlx_vehicles)
  societies = true,      -- company accounts (table rlx_societies)
  transactions = true,   -- statements: every movement of the bank and company accounts (table rlx_transactions)
  banking = true,        -- account numbers (IBAN) for characters and companies, bank cards (table rlx_bank_accounts)
  shops = true,          -- shops that buy or sell items (RLX.RegisterShop, RLX.OpenShop)
  properties = true,     -- homes: owners, keys, entering in a private instance, stash (table rlx_properties)
  -- Interaction
  points = true,         -- interaction points ("[E] ..."), markers, blips
  targets = true,        -- targeting options (shown by rlx_target)
  jobMenu = true,        -- the job menu (F6) and its actions
  requests = true,       -- requests to a player, accepted or refused (Y / N)
  -- World
  world = true,          -- GTA's own world: wanted level, its police, NPC drops... (Config.World)
  instances = true,      -- private dimensions (RLX.CreateInstance)
  props = true,          -- objects placed by resources (RLX.AddProp)
  objects = true,        -- living objects: kinds defined by resources, saved, streamed, with a state and interactions (RLX.DefineObject; table rlx_objects)
  peds = true,           -- NPCs placed by resources (RLX.AddPed)
  seasons = true,        -- seasons and a real layer of snow for everyone (Config.Seasons)
  decals = true,         -- images projected on the world and vehicles
  screens = true,        -- live pages on walls and vehicles
  zones = true,          -- zones watched by the server (RLX.AddZoneTrigger)
  routes = true,         -- checkpoint routes (races, deliveries)
  effects = true,        -- effects, sounds, audio, objects held in hand
  cinema = true,         -- camera paths, dialogs with an NPC, countdowns
  cron = true,           -- tasks at a time of day (RLX.AddCron)
  -- LS:MP
  photos = true,         -- the portrait of each character (Config.Photos)
  discord = true,        -- the card on the players' Discord profile (Config.Discord)
  spectate = true,       -- watching a player, seeing their game (staff)
  -- Staff
  logs = true,           -- log: files and Discord webhooks (server/config.lua)
  reports = true,        -- reports and tickets: /report, the staff answers (table rlx_reports; rlx_admin shows them)
  adminCommands = true,  -- /setjob, /giveitem, /car...
  playerCommands = true, -- /logout, /duty
}

---------------------------------------------------------------------------
-- Players and characters
---------------------------------------------------------------------------

-- Several characters per account (selection screen), or just one.
Config.Multicharacter = true
-- Number of characters per account (changeable per account: /setmaxchars).
Config.MaxCharacters = 3
-- Players can delete their characters from the selection screen.
Config.AllowCharacterDelete = true

-- Players without an LS:MP account (guests): refused by default. If allowed, they
-- play a temporary character, never saved.
Config.AllowGuests = false

-- An already connected account coming back: "kick-old" disconnects the old
-- session, "deny" refuses the new one.
Config.DuplicateAccount = "kick-old"

-- Limits of character creation.
Config.Identity = {
  nameMin = 2, nameMax = 20,
  minYear = 1920, maxYear = 2008,
  heightMin = 140, heightMax = 210,
}

-- Ped model depending on the chosen sex.
Config.Models = { m = "mp_m_freemode_01", f = "mp_f_freemode_01" }

-- Spawn of a new character (or a character without a position).
-- A resource can choose another place with the "spawn" hook.
Config.Spawn = { x = 195.0, y = -933.7, z = 30.7, heading = 145.0 }


---------------------------------------------------------------------------
-- Money
---------------------------------------------------------------------------

-- Accounts of each character. "starting": starting amount.
-- "hud": amount shown in the game HUD ("wallet" or "bank").
-- "item": the money is an item carried in the inventory (1 item = 1 $): it is
-- given, dropped, stored, stolen like any item, and the account's balance is how
-- many the player holds. Remove "item" to keep it as a plain account.
Config.Accounts = {
  { name = "money",       label = { en = "Cash", fr = "Liquide" }, starting = 500,  hud = "wallet", item = "cash" },
  { name = "bank",        label = { en = "Bank", fr = "Banque" }, starting = 5000, hud = "bank" },
  { name = "black_money", label = { en = "Dirty money", fr = "Argent sale" }, starting = 0, item = "dirty_money" },
}

-- Paycheck: every interval, the grade's salary is paid into this account.
Config.Paycheck = {
  intervalMinutes = 15,
  account = "bank",
  -- Pay only players on duty (jobs without duty are always paid).
  requireDuty = true,
  -- Take the paycheck from the job's company account (societies module).
  -- A company without enough money does not pay.
  fromSociety = false,
}

---------------------------------------------------------------------------
-- Jobs and gangs: shared/jobs.lua. Items: shared/items.lua.
---------------------------------------------------------------------------

-- Job and gang given at creation.
Config.DefaultJob = { name = "unemployed", grade = 0 }
Config.DefaultGang = { name = "none", grade = 0 }

---------------------------------------------------------------------------
-- Inventory
---------------------------------------------------------------------------

Config.Inventory = {
  -- Max weight carried, in grams.
  maxWeight = 30000,
  -- Max distance to give an item or money to someone.
  giveDistance = 3.0,
  -- Boxes of the grid (the first 5 are the hotbar, keys 1-5).
  slots = 40,
}

-- Items dropped on the ground (the inventory's "Drop"): a bag anyone can open
-- with the inventory key, standing next to it (it shows on the right side).
Config.Drops = {
  model = "prop_paper_bag_small",
  minutes = 15,             -- removed after this (0: until emptied)
  pickupPoint = false,      -- true: also a "[E] Pick up" point on the bag (for an inventory without that)
}

-- Items given when a character is created.
Config.StartingItems = {
  { name = "bread", count = 2 },
  { name = "water", count = 2 },
  { name = "id_card", count = 1 },
}

---------------------------------------------------------------------------
-- Character metadata (saved): starting values.
-- Any resource can add some with xPlayer.setMeta(key, value).
---------------------------------------------------------------------------

Config.DefaultMetadata = {
  isDead = false,
}

---------------------------------------------------------------------------
-- Statuses (status module): hunger, thirst, stress... kept in the metadata.
-- decay: change per interval (positive = decrease). damage: points of
-- health lost at each interval when the status is at 0 (or at max for an
-- "inverse" status like stress).
-- A resource adds some with RLX.RegisterStatus(name, definition).
---------------------------------------------------------------------------

Config.Status = {
  intervalSeconds = 60,
  list = {
    hunger = { label = { en = "Hunger", fr = "Faim" }, default = 100, min = 0, max = 100, decay = 1.0, damage = 5, color = "#f2a93b", hud = true },
    thirst = { label = { en = "Thirst", fr = "Soif" }, default = 100, min = 0, max = 100, decay = 1.5, damage = 5, color = "#3da5ff", hud = true },
    stress = { label = "Stress", default = 0,   min = 0, max = 100, decay = -0.5, color = "#c75cff", hud = true, inverse = true },
  },
}

---------------------------------------------------------------------------
-- Permits and licenses (licenses module). A resource adds some with
-- RLX.RegisterLicense(name, label).
---------------------------------------------------------------------------

Config.Licenses = {
  driver = { en = "Driving license", fr = "Permis de conduire" },
  moto = { en = "Motorcycle license", fr = "Permis moto" },
  truck = { en = "Truck license", fr = "Permis poids lourd" },
  weapon = { en = "Firearms license", fr = "Permis de port d'arme" },
  hunting = { en = "Hunting license", fr = "Permis de chasse" },
  business = { en = "Business license", fr = "Licence commerciale" },
}

-- Papers are items (documents module): the ID card, a card for each license
-- (given with the license, taken back when it is revoked) and the registration
-- papers of each owned vehicle. Each copy carries its holder: shown by someone
-- else, it still shows its holder. Lost papers: new ones at the city hall (rlx_basics).
Config.Documents = {
  idCard = true,
  licenseCards = true,
  vehiclePapers = true,
}

---------------------------------------------------------------------------
-- Weapons (weapons module)
---------------------------------------------------------------------------

Config.Loadout = {
  -- Max ammo per weapon.
  maxAmmo = 1000,
  -- The client reports the ammo fired every N seconds.
  ammoReportSeconds = 10,
}

-- How weapons are kept (shared/weapons.lua):
--   "items"   everything is an inventory item: a gun has a serial
--             number, the rounds of its magazine, a durability, attachments;
--             the spare rounds are ammo items (1 item = 1 round), loaded with R;
--             throwables are stackable items (1 item = 1 throw). Taken in hand
--             by using them (or keys 1-5). Given, stored, stolen, seized like
--             any item. Who owns a serial: the weapon registry, not the item.
--   "loadout" a list of weapons beside the inventory.
-- Switching to "items" turns the weapons a character already had into items.
Config.Weapons = {
  mode = "items",
  durability = true,         -- each shot wears the gun; at 0 it cannot be used (false: never)
  hotbar = true,             -- keys 1-5 use the items in slots 1-5 (key actions hotbar1..5)
  -- Taking a weapon in hand in a vehicle: "always", "passengers" (not the
  -- driver: they take it before getting in), "never".
  equipInVehicle = "passengers",
  -- Serial numbers: L = letter, N = digit ("LLLNNNNNN" -> KXR482913).
  serialFormat = "LLLNNNNNN",
  -- New guns are written in the registry under their owner (police: RLX.GetWeaponRegistration).
  registry = true,
  maxAmmo = 250,             -- the biggest magazine allowed
}

---------------------------------------------------------------------------
-- Owned vehicles (vehicles module)
---------------------------------------------------------------------------

Config.Vehicles = {
  -- Plate format: L = letter, N = digit, any other character kept as is. 8 characters at most.
  plateFormat = "NNLLLNNN",
  -- Garage given to a new vehicle.
  defaultGarage = "pillbox",
  -- Persistent vehicles: an owned vehicle left out stays where it was left,
  -- with its damage, lock and fuel: after its owner leaves, after a crash of
  -- the game, after a restart of the server. Destroyed: to the impound.
  -- false: vehicles left out go back to their garage when the server starts.
  persistent = true,
  -- How often the position and damage of vehicles out are saved (seconds).
  persistSeconds = 20,
  -- Keys are items (car_key, naming its plate): whoever holds one may lock the
  -- vehicle. The owner gets one when the vehicle comes out of a garage or the
  -- dealership and they hold none. false: the owner and the keys given, without items.
  keyItems = true,
}

---------------------------------------------------------------------------
-- GTA's own world (client/world.lua)
---------------------------------------------------------------------------
-- What the game does by itself, switched on (true) or off (false).
-- Pedestrians and traffic (how many, where) are set by LS:MP in server.cfg:
-- Population, PopulationPedDensity, PopulationVehicleDensity...
Config.World = {
  wantedLevel = false,       -- GTA's wanted stars (and the police chase that comes with them)
  -- Services the game sends by itself (its own police cars, helicopters,
  -- roadblocks, ambulances, fire trucks, army, gang backup).
  dispatch = { police = false, ambulance = false, fire = false, army = false, gangs = false },
  randomCops = false,        -- police cars and officers patrolling the streets
  distantSirens = false,     -- sirens heard far away in the city
  npcDropWeapons = false,    -- NPCs killed drop their weapon (a free gun for anyone)
  npcDropMoney = false,      -- NPCs killed or robbed drop cash
  vehicleRewards = false,    -- weapons and ammo found in police cars and other vehicles
  -- NPC gangs, security guards and the army attack players on sight (GTA).
  -- false: they leave players alone unless attacked.
  aggressiveNpcs = true,
  -- Health that comes back by itself (GTA: up to half). 0 = none; nil: the game's.
  healthRegen = nil,
  idleCamera = false,        -- the camera that starts turning after a while without moving
}

---------------------------------------------------------------------------
-- Seasons and snow (server/seasons.lua, client/seasons.lua; module "seasons")
---------------------------------------------------------------------------
-- A real layer of snow on the ground, roads and roofs (LS:MP), the same for
-- every player: feet and wheels leave tracks, it falls and melts slowly.
-- /season winter, /snow on|off, the staff panel (F9) or RLX.SetSeason / RLX.SetSnow.
Config.Seasons = {
  -- "manual": the season set with /season (kept across restarts);
  -- "calendar": the real date picks it (Config.Seasons.calendar).
  mode = "manual",
  -- The season of a first start in manual mode. "none": the world as GTA draws it.
  season = "none",
  -- Seconds for the snow to fall or melt when the season or /snow changes it.
  transitionSeconds = 120,
  -- A season's weathers (game names) take turns, one every weatherMinutes,
  -- instead of the LS:MP cycle. Without a list: the LS:MP cycle.
  weatherMinutes = 20,
  -- false (RP servers): every player sees the same snow, with or without its layer
  -- (the season decides). true: each player may turn the layer off on their own
  -- screen (/snowlayer off), for frames, but tracks are then not seen by all.
  playerChoice = false,
  -- Each season: snow (true/false), depth (m), layer = false for the game's own snow
  -- only (no layer: lighter on graphics cards), weathers (they take turns).
  list = {
    winter = { snow = true, depth = 0.22, weathers = { "XMAS", "SNOWLIGHT", "CLOUDS", "CLEAR", "XMAS" } },
    spring = { snow = false },
    summer = { snow = false },
    autumn = { snow = false },
    none = { snow = false },
  },
  -- Calendar mode: the months of each season (northern hemisphere).
  calendar = { winter = { 12, 1, 2 }, spring = { 3, 4, 5 }, summer = { 6, 7, 8 }, autumn = { 9, 10, 11 } },
}

-- Characters asleep: when a player disconnects, their character stays in the
-- world, asleep, where they left it (with their clothes), until they come
-- back. Kept across restarts of the server.
Config.Sleepers = {
  -- Also when going back to the character screen (/logout).
  onLogout = false,
  -- Removed after this many hours (0: never, until the player comes back).
  hours = 72,
  -- What the character does: an animation (lying asleep) or a scenario.
  anim = { dict = "timetable@tracy@sleep@", clip = "idle_c", flag = 1 },
  scenario = nil,
  invincible = true,
  -- "Zzz" above them, seen within this distance (0: nothing).
  labelDistance = 10.0,
}

---------------------------------------------------------------------------
-- Companies (societies module): one account per job marked
-- society = true in shared/jobs.lua, plus those created by resources.
---------------------------------------------------------------------------

Config.Societies = {
  -- Also create an account for each gang.
  gangs = false,
}

---------------------------------------------------------------------------
-- Stashes (stashes module). A resource creates its own with
-- RLX.RegisterStash("maison:12", { label, maxWeight, job, owner, coords }).
-- Weights in grams.
---------------------------------------------------------------------------

Config.Stashes = {
  defaultMaxWeight = 100000,
  -- One stash per company ("society:<job>"), for its employees from this grade.
  societies = { enabled = true, minGrade = 0, maxWeight = 500000 },
  -- Trunk ("trunk:<plate>") and glovebox ("glovebox:<plate>") of owned vehicles.
  trunks = { enabled = true, maxWeight = 60000, distance = 6.0,
    -- Other vehicles (traffic, /car...) also have a trunk and a glovebox,
    -- temporary ones: emptied when the vehicle disappears.
    anyVehicle = true },
  gloveboxes = { enabled = true, maxWeight = 8000 },
}

---------------------------------------------------------------------------
-- Statements (transactions module): the movements of these accounts are
-- kept in rlx_transactions (RLX.GetTransactions). Cash ("money") changes
-- with every purchase: left out by default.
---------------------------------------------------------------------------

Config.Transactions = {
  accounts = { "bank" },
  societies = true,     -- company accounts too (RLX.GetSocietyTransactions)
  keepDays = 90,        -- older lines are deleted when the server starts (0: kept forever)
}

-- Account numbers and cards (banking module). Every character and company has
-- an IBAN ("SA42 0001 2345 6789 0123": country, two check digits, the bank code,
-- then random digits). A bank card (item bank_card) is needed at the ATMs of rlx_bank.
-- Living objects (objects module): RLX.DefineObject, RLX.SpawnObject.
Config.Objects = {
  range = 120,          -- metres: an object exists as a game entity while a player of its dimension is this close (a kind can set its own)
  spawnPerTick = 40,    -- entities created per second at most (a player arriving in a crowded place)
  saveSeconds = 5,      -- changes are written to the database in one go, this often
  max = 20000,          -- objects on the server at most
  maxStateBytes = 8192, -- a state bigger than that is reported in the console (it goes to every player around)
}

-- Reports and tickets (reports module). A player calls the staff with /report;
-- a resource opens a ticket with RLX.CreateReport. Kept in the database.
Config.Reports = {
  permission = "rlx.admin.reports", -- the staff who see and handle tickets
  cooldown = 60,        -- seconds between two reports of a player
  maxOpen = 3,          -- open reports per player at most (0: no limit)
  maxLength = 500,      -- characters of a message
  keepDays = 30,        -- closed tickets older than that are deleted at start (0: kept forever)
  command = true,       -- /report and /reportreply (false: your own commands)
  -- Categories offered ("general" always exists). permission: only that staff sees them.
  categories = {
    -- bug = { label = { en = "Bug", fr = "Bug" } },
    -- refund = { label = { en = "Refund", fr = "Remboursement" }, permission = "rlx.reports.refund" },
  },
}

Config.Banking = {
  country = "SA",       -- two letters (San Andreas)
  bankCode = "0001",    -- the first digits of every number
  starterCard = true,   -- a new character gets their first card
}

---------------------------------------------------------------------------
-- Homes (properties module). A property = a door in the world and an
-- interior below; everyone who goes in gets the property's own instance,
-- so two owners of the same interior never meet. Created in game by the
-- staff (rlx_properties, /property) or by a resource (RLX.AddProperty).
---------------------------------------------------------------------------

Config.Properties = {
  account = "bank",     -- paid from (buying) and into (selling back)
  sellPercent = 60,     -- selling back to the city: this share of the price
  society = nil,        -- a company that receives the purchases (and pays the sales back), e.g. "realestate"
  maxOwned = 3,         -- properties one character may own (0: no limit)
  -- Keys are items (house_key): the buyer gets one, copies are made at the
  -- inside door, changing the locks makes every older key useless.
  -- false: a list of key holders (maxKeys), without items.
  keyItems = true,
  keyCopyPrice = 50,    -- a copy of the key (rlx_properties)
  locksPrice = 250,     -- changing the locks (rlx_properties; the owner who lost their keys too)
  maxKeys = 10,         -- key holders per property (without key items)
  -- The stash of each property ("property:<id>"), for its owner and key holders, inside.
  stashWeight = 150000,
  -- Jobs that may force a locked door (minimum grade), e.g. a police search.
  raidJobs = { police = 2 },
  -- The interiors a property can use. `spawn`: where you stand after the door
  -- (also the inside exit). `stash` and `wardrobe` (optional): extra points.
  interiors = {
    motel = { label = { en = "Motel room", fr = "Chambre de motel" },
      spawn = { x = 151.38, y = -1007.57, z = -99.0, heading = 0.0 } },
    low = { label = { en = "Small apartment", fr = "Petit appartement" },
      spawn = { x = 266.02, y = -1007.35, z = -101.01, heading = 0.0 } },
    medium = { label = { en = "Apartment", fr = "Appartement" },
      spawn = { x = 346.53, y = -1012.62, z = -99.2, heading = 0.0 } },
    trailer = { label = { en = "Trailer", fr = "Caravane" },
      spawn = { x = 1973.17, y = 3816.17, z = 33.43, heading = 30.0 } },
    house = { label = { en = "Small house", fr = "Petite maison" },
      spawn = { x = -14.31, y = -1440.39, z = 31.1, heading = 0.0 } },
  },
}

---------------------------------------------------------------------------
-- For developers
---------------------------------------------------------------------------

-- A hook that takes longer than slowHookMs (it delays the action it watches)
-- is reported in the console, and a query to the database that takes longer
-- than slowQueryMs. 0: never. profile: rlx profile measures where RLX's time
-- goes, per resource (a few table updates per call). Console: rlx doctor,
-- rlx stats, rlx profile, rlx trace <resource>.
Config.Dev = { slowHookMs = 5, slowQueryMs = 250, profile = true }

---------------------------------------------------------------------------
-- What LS:MP offers on top
---------------------------------------------------------------------------

-- Portrait of each character, rendered by the game in a separate scene
-- (ID card, character screen). /photo to take it again.
Config.Photos = { size = 256, quality = 80 }

-- Card on the players' Discord profile. {name}, {firstname}, {job}, {grade}, {players}.
Config.Discord = { details = "{name}", state = "{job} · {grade}" }

-- Names drawn by LS:MP above players (the account nickname):
-- "hidden" (RP server: rlx_hud shows the IDs to staff while holding Home),
-- "near" (only within `distance` m) or "default".
Config.Nametags = { mode = "hidden", distance = 10 }

-- Tabs of the pause menu (recent LS:MP clients): "map", "info", "gallery",
-- "stats" (SETTINGS always stays). hide: tabs removed; labels: tabs renamed
-- (1 to 32 characters), a name or { en = ..., fr = ... }.
--   Config.PauseMenu = { hide = { "stats", "gallery" }, labels = { info = { en = "Server", fr = "Serveur" } } }
Config.PauseMenu = { hide = {}, labels = {} }

-- Instances (RLX.CreateInstance): the dimensions RLX hands out start here.
-- Numbers below it stay free for your own fixed dimensions.
Config.InstanceFirstDimension = 1000

-- On-screen help ("[E] Garage") : "game" = GTA's help box, keys drawn by the game
-- from the player's keyboard ; "ui" = the rlx_ui page.
Config.TextUI = "game"

---------------------------------------------------------------------------
-- Death and respawn (death module)
---------------------------------------------------------------------------

Config.Death = {
  -- Delay before being able to respawn at the hospital.
  respawnSeconds = 15,
  hospital = { x = 298.6, y = -584.5, z = 43.26, heading = 70.0 },
  -- A dead player who reconnects comes back dead.
  persist = true,
  -- The game clears the area where a player is resurrected (NPCs, cars,
  -- objects around). true: brought back above the spot, then put down, so
  -- nothing around disappears. false: the plain lsmp.resurrect.
  reviveAbove = true,
  -- What is lost when respawning at the hospital.
  loseInventory = false,
  loseCash = false,
  loseWeapons = false,
}

---------------------------------------------------------------------------
-- Interaction points (points module)
---------------------------------------------------------------------------

Config.Points = {
  -- Default interaction key.
  key = 38, -- INPUT_PICKUP (E)
  -- Distance at which markers are drawn.
  drawDistance = 25.0,
}

---------------------------------------------------------------------------
-- Data visible to every player (the player's LS:MP meta).
-- Never the money or the inventory.
---------------------------------------------------------------------------

Config.PublicMeta = {
  job = true,   -- meta "rlx:job"  = { name, label, grade, gradeLabel, onDuty }
  gang = false, -- meta "rlx:gang"
  name = false, -- meta "rlx:name" = "Firstname Lastname"
}

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------

-- What changes together is saved together: an item given or a purchase is
-- never saved by half, even if the server crashes.
Config.Save = {
  -- A change goes to a journal on the disk (data/rlx/journal.log) at once, and to the
  -- database a little later. After a crash, or while the database is down, the
  -- journal gives back what the database had not received.
  journal = true,
  -- Milliseconds between a change and the journal.
  journalMs = 250,
  -- Seconds between a change and the database.
  databaseSeconds = 2,
}
-- The rest (position, hunger...) is saved every N seconds, on disconnection and
-- on server stop.
Config.SaveIntervalSeconds = 60

-- Every stack of items has a number and an origin, kept wherever it goes.
Config.ItemIdentity = {
  -- The same number somewhere else is a copy: refused, and written in the log.
  refuseDuplicates = true,
  -- The life of items (created, moved, removed, by which resource): "unique" for the unique
  -- ones (weapons, phones, keys, papers...), "all", or false. See: rlx item <number>.
  history = "unique",
  keepDays = 60,
}

---------------------------------------------------------------------------
-- What the resources may change (rlx rights, in the server console)
---------------------------------------------------------------------------

Config.Rights = {
  -- "open": a resource gets what it declares; one that declares nothing keeps every right.
  -- "strict": nothing without a declaration and your agreement (rlx rights accept <resource>).
  mode = "open",
  -- Your answers written here instead of the console: "all", "none", or a list of rights
  -- (money, items, vehicles, characters, players, societies, properties, stashes, world,
  -- registry, hooks, database, staff).
  -- The resources delivered with RLX are accepted; remove one to be asked about it.
  resources = {
    rlx_admin = "all", rlx_ambulance = "all", rlx_bank = "all", rlx_basics = "all", rlx_billing = "all", rlx_clotheshop = "all",
    rlx_dispatch = "all", rlx_doorlock = "all", rlx_emotes = "all", rlx_fuel = "all", rlx_garage = "all", rlx_police = "all",
    rlx_properties = "all", rlx_shops = "all", rlx_skin = "all", rlx_society = "all", rlx_vehiclekeys = "all", rlx_vehicleshop = "all",
  },
}
-- Position sent by the client every N seconds (for saving).
Config.PositionReportSeconds = 15

---------------------------------------------------------------------------
-- Log (logs module). The webhook addresses are in server/config.lua.
---------------------------------------------------------------------------

Config.Logs = {
  -- One file per day in rlx's data folder.
  file = true,
  -- Threshold above which a money movement is logged.
  moneyThreshold = 10000,
}

---------------------------------------------------------------------------
-- Away from keyboard (afk module)
---------------------------------------------------------------------------

-- A player who has not moved for `minutes` is AFK (event rlx:playerAfk,
-- RLX.IsPlayerAfk, shown in the staff panel). kick = true: kicked after
-- `kickMinutes` (permission rlx.afk.bypass: never).
Config.Afk = { minutes = 10, kick = false, kickMinutes = 30 }

---------------------------------------------------------------------------
-- Diagnostics
---------------------------------------------------------------------------

-- The steps of the placement mode (RLX.PlaceObject) written in the server
-- console. To find where the game stops if it crashes; false otherwise.
Config.TracePlacement = false