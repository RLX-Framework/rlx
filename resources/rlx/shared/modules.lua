-- RLX: the modules of the framework (Config.Modules in shared/config.lua).
--
-- Modules.on(name): is the module on? A module missing from Config.Modules is
-- on; only false turns it off.
-- Modules.FUNCTIONS: the RLX.* functions of each module. Called while their
-- module is off, they do nothing and return nil, "module_disabled:<module>"
-- (no error, nothing in the console): a resource can test it and adapt.

Modules = {}

function Modules.on(name)
  if name == "loadout" then name = "weapons" end -- its name before 0.28.0
  local m = Config.Modules
  return type(m) ~= "table" or m[name] ~= false
end

Modules.FUNCTIONS = {
  inventory = { "useItem", "moveItem", "splitItem", "giveItem", "openInventory", "closeInventory", "registerUsableItem" },
  weapons = { "registerWeapon", "getWeaponRegistration", "registerWeaponSerial", "unregisterWeaponSerial", "getWeaponList", "getWeaponState", "getLoadout" },
  status = { "registerStatus", "getStatus", "getStatuses" },
  licenses = { "registerLicense", "hasLicense", "getLicenses" },
  death = { "setRespawnDelay", "getDeathInfo", "respawn" },
  sleepers = { "getSleepers", "getSleeper", "removeSleeper" },
  afk = { "getPlayerPlaytime", "isPlayerAfk" },
  stashes = { "registerStash", "getStash", "openStash", "closeStash", "canAccessStash", "addStashItem", "removeStashItem", "clearStash",
    "getStashItemCount", "stashDeposit", "stashTake", "getOpenStash", "getVehicleStash" },
  drops = { "dropItem", "getDrops", "getNearbyDrop" },
  crafting = { "addRecipe", "removeRecipe", "addCraftingBench", "removeCraftingBench", "openCrafting", "craft", "canCraft", "getRecipes" },
  vehicles = { "addVehicle", "getVehicle", "getVehiclesByOwner", "setVehicleGarage", "setVehicleOwner", "removeVehicle", "spawnOwnedVehicle",
    "storeVehicle", "getVehiclePlate", "getSpawnedVehicle", "generatePlate",
    "giveVehicleKeys", "removeVehicleKeys", "hasVehicleKeys", "getVehicleKeys", "setVehicleLocked", "isVehicleLocked" },
  societies = { "registerSociety", "getSociety", "getSocieties", "getSocietyMoney", "addSocietyMoney", "removeSocietyMoney", "setSocietyMoney" },
  transactions = { "getTransactions", "getSocietyTransactions", "registerMoneyReason" },
  shops = { "registerShop", "removeShop", "getShop", "getShops", "openShop", "buyFromShop", "sellToShop" },
  properties = { "addProperty", "removeProperty", "getProperty", "getProperties", "getPropertiesByOwner", "setPropertyOwner",
    "givePropertyKey", "removePropertyKey", "hasPropertyAccess", "setPropertyLocked", "setPropertyData", "enterProperty", "exitProperty",
    "getPlayerProperty", "getPropertyInteriors", "getCurrentProperty", "buyProperty", "sellProperty", "addPropertyInterior", "changePropertyLocks" },
  banking = { "getIban", "getIbanOwner", "formatIban", "issueBankCard", "getBankCard" },
  documents = { "issueIdCard", "issueLicenseCard", "issueVehiclePapers", "getDocumentCard", "issueBadge" },
  seasons = { "setSeason", "getSeason", "getSeasons", "setSnow", "getSnow", "clearSnowTracks" },
  points = { "addPoint", "removePoint", "addBlip", "removeBlip", "setBlipSprite", "getPointCoords", "movePoint", "getPointsInRadius" },
  targets = { "addTarget", "removeTarget", "getTargetOptions", "getTargetDebug", "setTargetDebug", "runTarget" },
  jobMenu = { "registerJobAction", "unregisterJobAction", "getJobActions" },
  requests = { "requestPlayer" },
  instances = { "createInstance", "deleteInstance", "getInstance", "getInstances", "setPlayerInstance", "leaveInstance", "getPlayerInstance",
    "getInstancePlayers", "getCurrentInstance" },
  props = { "addProp", "updateProp", "removeProp", "getProp", "getProps", "getPropsInRadius", "getPropFromEntity" },
  peds = { "addPed", "updatePed", "removePed", "getPed", "getPeds", "getPedFromEntity", "playPedAnim" },
  decals = { "addDecal", "updateDecal", "removeDecal", "getDecal", "getDecals" },
  screens = { "addScreen", "removeScreen", "emitScreen", "getScreens" },
  zones = { "addZoneTrigger", "removeZoneTrigger", "getPlayersInZone", "isPlayerInZone" },
  routes = { "startRoute", "stopRoute", "getRoute" },
  effects = { "attachObject", "detachObject", "detachAllObjects", "getAttachedObjects", "playEffect", "playSoundAt", "playSoundFor",
    "playAudio", "stopAudio", "setAudioVolume" },
  cinema = { "playCamera", "stopCamera", "setCinemaMode", "isCinemaMode", "openDialog", "showCountdown" },
  cron = { "addCron", "removeCron" },
  photos = { "takePhoto", "getCharacterPhoto" },
  spectate = { "spectatePlayer", "stopSpectating", "getSpectating", "capturePlayerView" },
  logs = { "log" },
  objects = { "defineObject", "spawnObject", "getObject", "getObjects", "getObjectFromEntity", "setObjectState", "moveObject", "removeObject", "getObjectTypes" },
  reports = { "createReport", "getReport", "getReports", "getPlayerReports", "claimReport", "replyReport", "closeReport", "registerReportCategory" },
}

-- function name -> module
Modules.OF = {}
for module, list in pairs(Modules.FUNCTIONS) do
  for _, fn in ipairs(list) do Modules.OF[fn] = module end
end

-- The answer of a function whose module is off (nil, reason), or nil when it may run.
function Modules.refuse(fn)
  local module = Modules.OF[fn]
  if module and not Modules.on(module) then return "module_disabled:" .. module end
  return nil
end
