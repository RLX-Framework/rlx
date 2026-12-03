-- RLX Police: settings (texts: locales/).
--
-- F6 (on duty): cuff, escort, put in / take out of a vehicle, search, fine,
-- jail, ID card, licenses, vehicle info, unlock a vehicle, road objects.
-- Calls arrive in F6 > Calls (rlx_dispatch). The boss menu and the company
-- stash are in rlx_society; impound is in rlx_basics (F6 > Impound).
--
-- Other resources (server):
--   lsmp.call("rlx_police:isCuffed", source) -> boolean
--   lsmp.call("rlx_police:jail", source, minutes, reason) / lsmp.call("rlx_police:unjail", source)
--   lsmp.call("rlx_police:jailTime", source) -> seconds left, or nil
-- The player state "police:cuffed" (RLX.GetPlayerState) is true while cuffed.
-- Events (server): rlx_police:cuffed (target, state, officer), rlx_police:jailed
-- (target, minutes, reason, officer), rlx_police:released (target).

PoliceConfig = {
  job = "police",

  -- Search: without cuffs (and not unconscious), the person must accept.
  searchNeedsConsent = true,
  -- Cuffing plays the paired arrest animation on both players at once
  -- (LS:MP synchronized scene). false: a simple animation on the officer.
  cuffScene = true,

  -- Fines: a bill (rlx_billing) paid to the company, or taken from the bank
  -- at once without rlx_billing.
  fines = {
    { label = { en = "Speeding", fr = "Excès de vitesse" }, amount = 250 },
    { label = { en = "Running a red light", fr = "Feu rouge grillé" }, amount = 150 },
    { label = { en = "Dangerous driving", fr = "Conduite dangereuse" }, amount = 500 },
    { label = { en = "Driving without a license", fr = "Conduite sans permis" }, amount = 1000 },
    { label = { en = "Insult to an officer", fr = "Outrage à agent" }, amount = 750 },
    { label = { en = "Carrying a weapon without a license", fr = "Port d'arme sans permis" }, amount = 2500 },
  },
  maxFine = 100000,

  -- Jail: minimum grade to send someone there, longest time (minutes).
  jail = { minGrade = 1, maxMinutes = 120 },

  -- Road objects (F6 > Objects): placed in game (RLX.PlaceObject), kept for
  -- everyone, at most `maxObjects` per officer.
  objects = {
    { model = "prop_roadcone02a", label = { en = "Cone", fr = "Cône" } },
    { model = "prop_barrier_work05", label = { en = "Barrier", fr = "Barrière" } },
    { model = "prop_mp_barrier_02b", label = { en = "Police barrier", fr = "Barrière de police" } },
    { model = "prop_consign_02a", label = { en = "Road works sign", fr = "Panneau de travaux" } },
  },
  maxObjects = 20,

  -- Gunshots heard: an alert for the police (rlx_dispatch), an area around
  -- the shooter. chance in %. Weapons that never alert: ignored.
  shots = {
    enabled = true, chance = 100, cooldown = 30, radius = 90.0,
    ignored = { "WEAPON_STUNGUN", "WEAPON_FIREEXTINGUISHER", "WEAPON_PETROLCAN", "WEAPON_FLARE", "WEAPON_SNOWBALL", "WEAPON_BALL" },
  },

  -- Armory (on duty): weapons by min grade, ammo given with them.
  armory = {
    { weapon = "WEAPON_NIGHTSTICK", label = { en = "Nightstick", fr = "Matraque" }, grade = 0, ammo = 0 },
    { weapon = "WEAPON_FLASHLIGHT", label = { en = "Flashlight", fr = "Lampe torche" }, grade = 0, ammo = 0 },
    { weapon = "WEAPON_STUNGUN", label = { en = "Taser", fr = "Taser" }, grade = 0, ammo = 0 },
    { weapon = "WEAPON_COMBATPISTOL", label = { en = "Combat pistol", fr = "Pistolet de combat" }, grade = 1, ammo = 120 },
    { weapon = "WEAPON_PUMPSHOTGUN", label = { en = "Pump shotgun", fr = "Fusil à pompe" }, grade = 2, ammo = 60 },
    { weapon = "WEAPON_CARBINERIFLE", label = { en = "Carbine rifle", fr = "Carabine" }, grade = 3, ammo = 180 },
  },
  -- Equipment taken at the armory, as items (how many at most, min grade):
  -- handcuffs (needed to cuff: cuffItem), a bulletproof vest (used: full armor).
  equipment = {
    { item = "handcuffs", max = 1, grade = 0 },
    { item = "armor_vest", max = 1, grade = 0 },
  },
  cuffItem = "handcuffs",  -- nil: cuffing needs no item
  badge = true,            -- the armory hands the officer's badge (an item that shows who they are)

  -- Job vehicles (min grade). The plate starts with `platePrefix`.
  vehicles = {
    { model = "police", label = { en = "Cruiser", fr = "Patrouilleur" }, grade = 0 },
    { model = "police2", label = { en = "Buffalo", fr = "Buffalo" }, grade = 1 },
    { model = "police3", label = { en = "Interceptor", fr = "Intercepteur" }, grade = 2 },
    { model = "policeb", label = { en = "Motorbike", fr = "Moto" }, grade = 1 },
    { model = "policet", label = { en = "Transport van", fr = "Fourgon" }, grade = 2 },
  },
  platePrefix = "LSPD",

  -- Uniforms: components { [component] = { drawable, texture } } and props
  -- { [anchor] = { drawable, texture } } (-1 = none), per sex.
  outfits = {
    m = { components = { [3] = { 41, 0 }, [4] = { 25, 0 }, [6] = { 25, 0 }, [8] = { 58, 0 }, [10] = { 0, 0 }, [11] = { 55, 0 } }, props = { [0] = { 46, 0 } } },
    f = { components = { [3] = { 44, 0 }, [4] = { 34, 0 }, [6] = { 27, 0 }, [8] = { 35, 0 }, [10] = { 0, 0 }, [11] = { 48, 0 } }, props = { [0] = { 45, 0 } } },
  },
}

-- Places (Mission Row police station). Move them to your map.
PoliceStation = {
  blip = { coords = { x = 425.1, y = -979.5, z = 30.7 }, sprite = 60, color = 29, label = { en = "Police station", fr = "Commissariat" } },
  cloakroom = { x = 452.6, y = -992.8, z = 30.69 },
  armory = { x = 451.7, y = -980.1, z = 30.69 },
  garage = { x = 454.6, y = -1017.4, z = 28.4 },
  vehicleSpawn = { x = 438.4, y = -1018.3, z = 27.7, heading = 90.0 },
}

-- Bolingbroke penitentiary: where prisoners stay (`radius` around `inside`)
-- and where they come out.
Jail = {
  inside = { x = 1641.6, y = 2571.0, z = 45.56, heading = 180.0 },
  radius = 160.0,
  release = { x = 1847.0, y = 2586.0, z = 45.67, heading = 270.0 },
}

RLX.Localize(PoliceConfig)
RLX.Localize(PoliceStation)
