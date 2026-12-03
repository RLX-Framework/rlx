-- RLX: weapons as inventory items (Config.Weapons.mode = "items").
--
-- A firearm is a unique item ("weapon_pistol") whose metadata holds its serial
-- number, the rounds in its magazine, its durability, its attachments and tint:
--   { serial = "KXR482913", ammo = 12, durability = 100, components = {}, tint = 0 }
-- Who owns a serial is not written on the weapon: it is in the weapon
-- registry (table rlx_weapon_registry, RLX.GetWeaponRegistration(serial)).
-- The magazine is in the weapon; the spare rounds are AMMO ITEMS in the
-- inventory (1 item = 1 round): reloading (R, or using the ammo item) takes them.
-- Throwables (molotov, grenade...) are stackable items: one item = one throw.
--
-- WeaponList[item] = {
--   label, weight,
--   kind  = "gun" | "melee" | "throwable" | "tool"  (tool: no count, e.g. extinguisher)
--   ammo  = the ammo item of a gun, clip = magazine size,
--   wear  = durability lost per shot (Config.Weapons.durability),
-- }
-- A resource can add some while running: RLX.RegisterWeapon("weapon_x", { ... }).

local function gun(label, weight, ammo, clip, wear) return { label = label, weight = weight, kind = "gun", ammo = ammo, clip = clip, wear = wear } end
local function melee(label, weight) return { label = label, weight = weight, kind = "melee" } end
local function throw(label, weight) return { label = label, weight = weight, kind = "throwable" } end
local function tool(label, weight, wear) return { label = label, weight = weight, kind = "tool", wear = wear or 0 } end

WeaponList = {
  -- Melee
  weapon_knife       = melee({ en = "Knife", fr = "Couteau" }, 300),
  weapon_dagger      = melee({ en = "Antique dagger", fr = "Dague" }, 400),
  weapon_bat         = melee({ en = "Baseball bat", fr = "Batte de baseball" }, 900),
  weapon_bottle      = melee({ en = "Broken bottle", fr = "Bouteille cassée" }, 300),
  weapon_crowbar     = melee({ en = "Crowbar", fr = "Pied-de-biche" }, 1500),
  weapon_golfclub    = melee({ en = "Golf club", fr = "Club de golf" }, 800),
  weapon_hammer      = melee({ en = "Hammer", fr = "Marteau" }, 600),
  weapon_hatchet     = melee({ en = "Hatchet", fr = "Hachette" }, 1000),
  weapon_knuckle     = melee({ en = "Knuckle duster", fr = "Poing américain" }, 200),
  weapon_machete     = melee({ en = "Machete", fr = "Machette" }, 1000),
  weapon_switchblade = melee({ en = "Switchblade", fr = "Cran d'arrêt" }, 150),
  weapon_nightstick  = melee({ en = "Nightstick", fr = "Matraque" }, 600),
  weapon_wrench      = melee({ en = "Pipe wrench", fr = "Clé à molette" }, 1200),
  weapon_battleaxe   = melee({ en = "Battle axe", fr = "Hache de combat" }, 2000),
  weapon_poolcue     = melee({ en = "Pool cue", fr = "Queue de billard" }, 500),
  weapon_flashlight  = melee({ en = "Flashlight", fr = "Lampe torche" }, 400),
  -- Tools and non-lethal (no count)
  weapon_stungun     = tool({ en = "Taser", fr = "Taser" }, 400, 0.2),
  weapon_fireextinguisher = tool({ en = "Fire extinguisher", fr = "Extincteur" }, 4000),
  weapon_petrolcan   = tool({ en = "Petrol can", fr = "Bidon d'essence" }, 4000),
  -- Throwables: one item = one throw
  weapon_molotov       = throw({ en = "Molotov cocktail", fr = "Cocktail Molotov" }, 600),
  weapon_grenade       = throw({ en = "Grenade", fr = "Grenade" }, 400),
  weapon_smokegrenade  = throw({ en = "Smoke grenade", fr = "Grenade fumigène" }, 400),
  weapon_bzgas         = throw({ en = "Tear gas", fr = "Gaz lacrymogène" }, 400),
  weapon_flare         = throw({ en = "Flare", fr = "Fusée éclairante" }, 200),
  weapon_stickybomb    = throw({ en = "Sticky bomb", fr = "Bombe collante" }, 800),
  weapon_pipebomb      = throw({ en = "Pipe bomb", fr = "Bombe artisanale" }, 700),
  weapon_proxmine      = throw({ en = "Proximity mine", fr = "Mine de proximité" }, 900),
  weapon_snowball      = throw({ en = "Snowball", fr = "Boule de neige" }, 100),
  weapon_ball          = throw({ en = "Ball", fr = "Balle" }, 100),
  -- Pistols
  weapon_pistol        = gun({ en = "Pistol", fr = "Pistolet" }, 1000, "ammo_pistol", 12, 0.15),
  weapon_pistol_mk2    = gun({ en = "Pistol Mk II", fr = "Pistolet Mk II" }, 1100, "ammo_pistol", 12, 0.12),
  weapon_combatpistol  = gun({ en = "Combat pistol", fr = "Pistolet de combat" }, 1000, "ammo_pistol", 12, 0.12),
  weapon_appistol      = gun({ en = "AP pistol", fr = "Pistolet automatique" }, 1100, "ammo_pistol", 18, 0.15),
  weapon_pistol50      = gun({ en = "Pistol .50", fr = "Pistolet .50" }, 1300, "ammo_pistol", 9, 0.2),
  weapon_heavypistol   = gun({ en = "Heavy pistol", fr = "Pistolet lourd" }, 1200, "ammo_pistol", 18, 0.15),
  weapon_snspistol     = gun({ en = "SNS pistol", fr = "Pistolet SNS" }, 700, "ammo_pistol", 6, 0.2),
  weapon_vintagepistol = gun({ en = "Vintage pistol", fr = "Pistolet vintage" }, 900, "ammo_pistol", 7, 0.15),
  weapon_ceramicpistol = gun({ en = "Ceramic pistol", fr = "Pistolet en céramique" }, 800, "ammo_pistol", 12, 0.2),
  weapon_revolver      = gun({ en = "Heavy revolver", fr = "Revolver lourd" }, 1400, "ammo_pistol", 6, 0.2),
  weapon_doubleaction  = gun({ en = "Double-action revolver", fr = "Revolver double action" }, 1200, "ammo_pistol", 6, 0.2),
  weapon_flaregun      = gun({ en = "Flare gun", fr = "Pistolet de détresse" }, 800, "ammo_flare", 1, 0),
  -- SMGs
  weapon_microsmg      = gun({ en = "Micro SMG", fr = "Micro SMG" }, 2000, "ammo_smg", 16, 0.08),
  weapon_minismg       = gun({ en = "Mini SMG", fr = "Mini SMG" }, 1800, "ammo_smg", 20, 0.08),
  weapon_machinepistol = gun({ en = "Machine pistol", fr = "Pistolet-mitrailleur" }, 1800, "ammo_smg", 12, 0.08),
  weapon_smg           = gun({ en = "SMG", fr = "SMG" }, 2500, "ammo_smg", 30, 0.06),
  weapon_assaultsmg    = gun({ en = "Assault SMG", fr = "SMG d'assaut" }, 2800, "ammo_smg", 30, 0.06),
  weapon_combatpdw     = gun({ en = "Combat PDW", fr = "PDW de combat" }, 2700, "ammo_smg", 30, 0.06),
  weapon_gusenberg     = gun({ en = "Gusenberg sweeper", fr = "Gusenberg" }, 4000, "ammo_smg", 30, 0.06),
  -- Rifles
  weapon_assaultrifle  = gun({ en = "Assault rifle", fr = "Fusil d'assaut" }, 3500, "ammo_rifle", 30, 0.05),
  weapon_carbinerifle  = gun({ en = "Carbine rifle", fr = "Carabine" }, 3200, "ammo_rifle", 30, 0.05),
  weapon_advancedrifle = gun({ en = "Advanced rifle", fr = "Fusil avancé" }, 3300, "ammo_rifle", 30, 0.05),
  weapon_specialcarbine = gun({ en = "Special carbine", fr = "Carabine spéciale" }, 3300, "ammo_rifle", 30, 0.05),
  weapon_bullpuprifle  = gun({ en = "Bullpup rifle", fr = "Fusil bullpup" }, 3100, "ammo_rifle", 30, 0.05),
  weapon_compactrifle  = gun({ en = "Compact rifle", fr = "Fusil compact" }, 2600, "ammo_rifle", 30, 0.06),
  weapon_militaryrifle = gun({ en = "Military rifle", fr = "Fusil militaire" }, 3600, "ammo_rifle", 30, 0.05),
  weapon_tacticalrifle = gun({ en = "Service carbine", fr = "Carabine de service" }, 3200, "ammo_rifle", 30, 0.05),
  -- Machine guns
  weapon_mg            = gun({ en = "MG", fr = "Mitrailleuse" }, 9000, "ammo_mg", 54, 0.04),
  weapon_combatmg      = gun({ en = "Combat MG", fr = "Mitrailleuse de combat" }, 9000, "ammo_mg", 100, 0.04),
  -- Shotguns
  weapon_pumpshotgun   = gun({ en = "Pump shotgun", fr = "Fusil à pompe" }, 3400, "ammo_shotgun", 8, 0.3),
  weapon_sawnoffshotgun = gun({ en = "Sawed-off shotgun", fr = "Fusil à canon scié" }, 2500, "ammo_shotgun", 8, 0.35),
  weapon_assaultshotgun = gun({ en = "Assault shotgun", fr = "Fusil à pompe d'assaut" }, 4000, "ammo_shotgun", 8, 0.2),
  weapon_bullpupshotgun = gun({ en = "Bullpup shotgun", fr = "Fusil à pompe bullpup" }, 3500, "ammo_shotgun", 14, 0.25),
  weapon_heavyshotgun  = gun({ en = "Heavy shotgun", fr = "Fusil à pompe lourd" }, 4200, "ammo_shotgun", 6, 0.25),
  weapon_dbshotgun     = gun({ en = "Double barrel shotgun", fr = "Fusil à double canon" }, 3000, "ammo_shotgun", 2, 0.35),
  weapon_musket        = gun({ en = "Musket", fr = "Mousquet" }, 4000, "ammo_shotgun", 1, 0.5),
  -- Snipers
  weapon_sniperrifle   = gun({ en = "Sniper rifle", fr = "Fusil de précision" }, 5000, "ammo_sniper", 10, 0.4),
  weapon_marksmanrifle = gun({ en = "Marksman rifle", fr = "Fusil de tireur d'élite" }, 4500, "ammo_sniper", 8, 0.3),
  weapon_heavysniper   = gun({ en = "Heavy sniper", fr = "Sniper lourd" }, 6500, "ammo_sniper", 6, 0.5),
  -- Heavy
  weapon_rpg           = gun({ en = "RPG", fr = "Lance-roquettes" }, 7000, "ammo_rocket", 1, 0.5),
  weapon_grenadelauncher = gun({ en = "Grenade launcher", fr = "Lance-grenades" }, 6000, "ammo_grenadelauncher", 10, 0.3),
  weapon_compactlauncher = gun({ en = "Compact launcher", fr = "Lance-grenades compact" }, 3000, "ammo_grenadelauncher", 1, 0.3),
  weapon_minigun       = gun({ en = "Minigun", fr = "Minigun" }, 15000, "ammo_mg", 1000, 0.01),
  weapon_firework      = gun({ en = "Firework launcher", fr = "Lance-feux d'artifice" }, 4000, "ammo_firework", 1, 0),
}

-- Ammo: 1 item = 1 round (a box of 50 is 50 items). The weight is per round.
AmmoList = {
  ammo_pistol  = { label = { en = "Pistol rounds", fr = "Balles de pistolet" }, weight = 8 },
  ammo_smg     = { label = { en = "SMG rounds", fr = "Balles de SMG" }, weight = 8 },
  ammo_rifle   = { label = { en = "Rifle rounds", fr = "Balles de fusil" }, weight = 12 },
  ammo_mg      = { label = { en = "Machine gun rounds", fr = "Balles de mitrailleuse" }, weight = 12 },
  ammo_shotgun = { label = { en = "Shotgun shells", fr = "Cartouches de fusil à pompe" }, weight = 30 },
  ammo_sniper  = { label = { en = "Sniper rounds", fr = "Balles de sniper" }, weight = 25 },
  ammo_flare   = { label = { en = "Flare cartridges", fr = "Cartouches de détresse" }, weight = 60 },
  ammo_rocket  = { label = { en = "Rockets", fr = "Roquettes" }, weight = 2500 },
  ammo_grenadelauncher = { label = { en = "40 mm grenades", fr = "Grenades de 40 mm" }, weight = 250 },
  ammo_firework = { label = { en = "Firework rockets", fr = "Fusées d'artifice" }, weight = 300 },
}

-- As items (in items mode): unique firearms, melee and tools; stackable
-- throwables and ammo.
if Config.Weapons and Config.Weapons.mode == "items" then
  for name, w in pairs(WeaponList) do
    Items[name] = Items[name] or { label = w.label, weight = w.weight, unique = w.kind ~= "throwable", usable = true, close = true, weapon = true }
  end
  for name, a in pairs(AmmoList) do
    Items[name] = Items[name] or { label = a.label, weight = a.weight, usable = true, close = true,
      description = { en = "Use (or R) with the weapon in hand: reload.", fr = "À utiliser (ou R) l'arme en main : recharger." } }
  end
end
