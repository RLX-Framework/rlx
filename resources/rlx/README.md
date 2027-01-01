# RLX

**RLX** is a free RP framework for LS:MP. It provides the base of a server (accounts, characters, money and statements, jobs, gangs, items, weapons, vehicles and their keys, companies, shops, homes, statuses, licenses, interface, interaction points, commands, logs, saving) and **everything is modular**:

- each part turns off with one line ([modules](#modules)) and can be replaced by your own resource ([Replace a part](#replace-a-part));
- your resources add their own methods to `xPlayer`, or **replace** the framework's (to plug in another inventory, another bank…);
- hooks let you block or change every important action, and you can create your own;
- jobs, items, accounts, statuses, licenses and companies can be added while the server runs;
- more than 50 events, on the server and on the client;
- English and French built in (`Config.Locale`), and labels can be written in several languages.

Simple to use: `RLX.GetPlayer(source)` returns an `xPlayer` with `addMoney`, `job`, `addItem`… It needs nothing else: no other resource is required to run a server, RLX handles the arrival of players, the characters, the chat and everything around them.

**License.** RLX is free software under the GNU General Public License v3.0 (the `LICENSE` file of the package): you can use it, study it, change it and share it. Any version you distribute, changed or not, must stay under the same license and come with its source.

### The resources

| Resource | Role |
| --- | --- |
| `rlx` | **The core**: players, money and statements, jobs, items, vehicles and keys, companies, shops, homes, database, hooks, API. No web page. |
| `rlx_ui` | Notifications, menus, inputs, confirmations, progress bar, settings page |
| `rlx_identity` | Character choice, creation, deletion |
| `rlx_skin` | Appearance editor |
| `rlx_inventory` | Inventory window, stashes next to it (company, vehicle trunk and glovebox) |
| `rlx_hud` | Right of the minimap: job and gang with their grade, cash and bank, round gauges (health, armor, hunger, thirst, stress, voice, radio); speedometer, street |
| `rlx_death` | Unconsciousness screen, respawn |
| `rlx_whitelist` | Whitelist (`/whitelist`) |
| `rlx_chat` | Chat, `/` commands |
| `rlx_basics` | Basic items, `/pay`, example F6 actions (repair, impound), examples to copy |
| `rlx_police` | Police job: cuffs, escort, search, fines, jail, ID and license checks, road objects, gunshot alerts, armory, vehicles |
| `rlx_ambulance` | EMS job: revive, treatments, distress call (H), longer respawn while a medic is on duty, pharmacy, hospital reception |
| `rlx_dispatch` | Emergency calls: `/911`, `/ems`, alerts from resources, animated card on screen, flashing blip with a pulsing circle, F6 > Calls |
| `rlx_admin` | Staff panel (F9): players (sheet, inventory, job, give, sanctions, history, playtime, AFK, watch live), reports, sanctions, self tools, everyone at once, developer tools, journal |
| `rlx_shops` | Every shop of the map (24/7, LTD, Rob's Liquor, hardware stores, Ammu-Nation) and a pawn shop, configurable |
| `rlx_bank` | Banks and every ATM of the map (Alt, with your bank card): account numbers (IBAN), deposit, withdrawal, transfer, statement, bank cards |
| `rlx_garage` | Garages and impound of owned vehicles |
| `rlx_society` | Boss menu: account and statement, employees, hiring; company stash |
| `rlx_properties` | Homes: buy, enter, keys (items, copies, new locks), lock, storage and wardrobe inside, doorbell, police search; created in game (`/property`) |
| `rlx_billing` | Bills (`/bill`, F6 → Bill, `/bills`) |
| `rlx_vehicleshop` | Car dealership: catalogue, purchase, the vehicle is yours |
| `rlx_target` | Targeting: hold Alt, aim, click (LS:MP picker) |
| `rlx_voice` | Proximity voice, radio, calls (LS:MP built-in voice) |
| `rlx_vehiclekeys` | Keys (items) and locking (L, or the key as a remote), lockpicking |
| `rlx_doorlock` | Lockable doors: jobs, gangs, items, auto-lock, lockpicking, doors created in game |
| `rlx_fuel` | Fuel, pumps, jerry can |
| `rlx_vehicle` | Seatbelt (B), vehicle menu (F7) |
| `rlx_clotheshop` | Clothes, barbers, masks, wardrobe |
| `rlx_emotes` | Emotes, walk styles, hands up, crouch |
| `rlx_ipl` | GTA V and Online IPLs and interiors (standalone) |

The resources other than `rlx` are **facade resources**: they use only the public API, exactly like yours. To change one, disable it and put yours. If it is missing, the core copes: nothing breaks ([details](#facade-resources-and-their-contracts)).

---

## Contents

The documentation has three parts:

**[Start](#start)**: install RLX, set it up, write your first resource.
[Installation](#installation) · [Your first resource](#your-first-resource) · [Configuration](#configuration) · [Modules](#modules) · [Languages](#languages) · [LS:MP capabilities](#lsmp-capabilities) · [Rights of the resources](#rights-of-the-resources) · [Development mode: hot reload](#development-mode-hot-reload) · [JavaScript and TypeScript](#javascript-and-typescript) · [Developer tools](#developer-tools) · [Versions and compatibility](#versions-and-compatibility) · [Good to know](#good-to-know)

**[Reference](#reference)**: every function, object, hook and event.
[How the API is named](#how-the-api-is-named) · [Error codes](#error-codes) · [Server API](#server-api) · [The xPlayer object](#the-xplayer-object) · [Hooks](#hooks) · [Events](#events) · [Transactions](#transactions) · [States, zones, net events, instances, decals](#states-zones-net-events-instances-decals) · [Seasons and snow](#seasons-and-snow) · [Props, aim and placement](#props-aim-and-placement) · [Living objects](#living-objects) · [Interface](#interface-menus-inputs-progress) · [Interaction points and blips](#interaction-points-and-blips) · [Owned vehicles](#owned-vehicles) · [Vehicle keys and locks](#vehicle-keys-and-locks) · [Companies](#companies) · [Statements and transfers](#statements-and-transfers) · [Account numbers and bank cards](#account-numbers-and-bank-cards) · [Shops](#shops) · [Homes](#homes) · [Stashes](#stashes) · [The life of an item](#the-life-of-an-item) · [Job menu (F6)](#job-menu-f6) · [Statuses, licenses, weapons](#statuses-licenses-weapons) · [Offline characters](#offline-characters) · [Logs](#logs-files-and-discord) · [Reports and tickets](#reports-and-tickets) · [Commands](#commands) · [Database](#database) · [Client API and game tools](#client-api-and-game-tools) · [Keys and settings](#player-keys-and-settings) · [What LS:MP adds](#what-lsmp-adds)

**[Replace a part](#replace-a-part)**: turn off what you do not want, put your own resource instead.
[How to replace a part](#how-to-replace-a-part) · [Facade resources and their contracts](#facade-resources-and-their-contracts) · [Extending or replacing xPlayer](#extending-or-replacing-xplayer) · [The bundled resources](#the-bundled-resources)

---

# Start

## Installation

1. An up-to-date LS:MP server.
2. Copy the `rlx` and `rlx_…` folders into the server's `resources/` (at least `rlx`; the others are optional, see [Replace a part](#replace-a-part)).
3. Create a MySQL / MariaDB database and user, then fill them in `rlx/server/config.lua` (this file is never sent to players). The tables are created by themselves on the first start.
4. In `resources.json`, take `rlx` out of the sandbox (required for MySQL):
   ```json
   "rlx": { "enabled": true, "sandbox": false }
   ```
5. RLX needs no other resource: it spawns the players itself, after the character choice, and brings its own chat. Remove any other resource that does the same.
6. Give admin rights in the LS:MP panel (Permissions tab). The `admin` group has everything (`*`). For a moderator, allow for example `rlx.command.revive` and `rlx.command.tp`.
7. Restart the server. The console should show `[RLX] framework … loaded`, `[RLX] database ready` then `[RLX] synchronous bridge OK`.

Each resource already declares the LS:MP capabilities it needs (kicking, the clock, voice…): nothing to grant by hand. See [LS:MP capabilities](#lsmp-capabilities).

> **LS:MP accounts.** Characters are tied to the LS:MP account (`lsmpId`). Without player verification, a modified client can claim to be another account. Turn it on for a public server: `VerifyLsmpIntegrity=true` in `server.cfg` ("Verify players with LS:MP" in the admin panel). It needs a server `Token` and is free on every LS:MP plan. While it is off, RLX says so once in the console.

---

## Your first resource

1. In your `manifest.json`: depend on `rlx` and load its library, `@rlx/lib/rlx.lua` (exported by `rlx`, nothing to copy). Declare the LS:MP capabilities your server scripts use (`[]` when they need none, see [LS:MP capabilities](#lsmp-capabilities)):
   ```json
   {
     "dependencies": "rlx",
     "capabilities": [],
     "shared_scripts": ["@rlx/lib/rlx.lua", "locales/*.lua"],
     "server_scripts": ["server/main.lua"],
     "client_scripts": ["client/main.lua"]
   }
   ```
2. Use the `RLX` table:
   ```lua
   lsmp.onClient("shop:buy", function(source, item)
     local xPlayer = RLX.GetPlayer(source)
     if not xPlayer then return end
     if xPlayer.removeMoney(5, "shop") then
       xPlayer.addItem(item, 1)
     else
       xPlayer.showNotification("Not enough money", "error")
     end
   end)
   ```

`rlx_basics` is a complete example to copy: usable items, a command, job menu actions, translations, and the `/guidedemo` and `/screendemo` showcases.

### The library

`lib/rlx.lua` holds no game logic: it turns your calls into messages to the `rlx` resource. `rlx` exports it (`shared_exports`) and it runs inside **your** resource, with its name, handlers and budget. Every resource uses the library of the RLX it runs with: **nothing to do when RLX evolves**. In development mode, reloading `rlx` reloads the resources that load its library.

- Any `RLX.Xxx` function the library does not define is passed as is to the framework.
- `RLX.LIB_VERSION`, at the top of `lib/rlx.lua`, is the version of RLX.

**In JavaScript or TypeScript**, load `@rlx/lib/rlx.js` instead: the same functions, as Promises ([JavaScript and TypeScript](#javascript-and-typescript)).

**In your editor**, `rlx/types` gives the completion and the documentation of every function ([Developer tools](#developer-tools)).

---

## Configuration

| File | What it holds |
| --- | --- |
| `rlx/shared/config.lua` | Everything about the framework: the [modules](#modules), language, characters, money, inventory, weapons, vehicles, death, the GTA world… Also sent to players: nothing secret. |
| `rlx/server/config.lua` | Server only: the database and the Discord webhooks. Never sent to players. |
| `rlx/shared/jobs.lua`, `items.lua`, `weapons.lua`, `keys.lua` | Jobs and gangs, items, weapons and ammunition, default keys. |
| `rlx/locales/*.lua` | The framework's texts, one file per language. |
| `<resource>/shared/config.lua` | The settings of each `rlx_…` resource (shops, garages, police…). |
| `<resource>/locales/*.lua` | Its texts. |

Jobs, items, accounts, statuses, licenses, companies and stashes can also be added while the server runs, by any resource ([Registries](#registries-while-running-from-any-resource)).

### Settings from LSAdmin

Any setting of `rlx/shared/config.lua`, `rlx/shared/items.lua`, `rlx/shared/jobs.lua` and `rlx/server/config.lua` can also be given through LS:MP: in the admin panel (LSAdmin, Resources > rlx > Config), with the console command `config set`, in `server.cfg` or in the `config` of `rlx` in `resources.json`. They are laid over the values of RLX's files without editing them, so an update of RLX never erases them, and a change saved in LSAdmin applies at once.

| Setting | Changes |
| --- | --- |
| `Locale` | `Config.Locale` |
| `Seasons.layer` · `Reports.cooldown` | `Config.Seasons.layer` · `Config.Reports.cooldown` (a dot for each level) |
| `Items.bread.weight` · `Items.churro` | one field of an item · a whole item, new or not (JSON) |
| `Jobs.taxi` · `Gangs.<name>` | a job or a gang (JSON, its grades as a list) |
| `Licenses.fishing` · `Accounts.bank.starting` | a license (its name) · an entry of a list, found by its name |
| `Reports.categories` · `Reports` | a whole table (JSON) |
| `server.database.password` · `server.webhooks.reports` | `ServerConfig.database.password` · `ServerConfig.webhooks.reports` (server only) |

A list or a table is given as JSON text, typed as it is in LSAdmin (Add value, type text):

```
Items.churro     {"label": "Churro", "weight": 120, "usable": true}
Jobs.taxi        {"label": "Taxi", "grades": [{"grade": 0, "name": "driver", "label": "Driver", "salary": 80}]}
Items.bread      {"weight": 300, "label": "Baguette"}
```

```json
"rlx": {
  "enabled": true, "sandbox": false,
  "config": {
    "Locale": { "value": "fr", "replicated": true },
    "Reports.cooldown": 30,
    "server.database.password": "my password"
  }
}
```

- A value written `{ "value": ..., "replicated": true }` (or `ReplicatedConfig.<key>` in `server.cfg`) is also sent to the players: use it for the settings the players' games use too, such as `Locale`. A plain value stays on the server.
- **Never send a `server.*` setting to the players**: keep it plain (server only). With the database password there, `rlx/server/config.lua` can keep `CHANGE_ME` and the resource folder holds no secret.
- A value keeps the type of the setting it replaces: `"30"` becomes the number `30` for a number. A plain text can replace a name in several languages (`{ en = "Bread", fr = "Pain" }`).
- On a table, a JSON object completes it field by field (the other fields stay; `null` removes one) and a JSON list replaces it whole. The more precise setting comes after: `Reports.cooldown` wins over a `cooldown` given in `Reports`.
- An entry of a list is found by its `id` or its `name`: `Accounts.bank`, `Shops.superette`.
- A new entry can be added to a table whose entries are all of one kind (items, jobs, gangs, licenses...): a JSON object like the others, or a text among texts. Never at the top: a typo does not create a setting, it is ignored.
- Items, jobs, gangs, licenses, statuses and accounts changed while running are registered again and sent to the players at once. When the setting is removed, what was there comes back, including an entry another resource registered with the same name (as long as the setting is there, it stays on top of it).
- Players in game follow at once: the name and salary of their job or gang, the items they carry, a new account (at 0) or status. A job or an item that no longer exists is kept by those who have it, under its technical name and without salary or weight, and comes back whole with its setting; at the next connection, a job that still does not exist becomes `Config.DefaultJob`. `/removeitem` also takes away an item that no longer exists.
- `rlx doctor` lists the settings taken from LS:MP and the ones refused (with why); secrets are never shown, not even when refused. A refusal while running is said in the console at once, and the value before stays.
- A change saved in LSAdmin applies at once and sends the local event `rlx:configChanged` (`key, value, previous`; nothing for a `server.*` setting). The settings RLX reads only at start (`Modules`, the database) take effect at the next start.
- Your own resources get the same with [`RLX.UseConfig`](#settings-of-your-resources-rlxuseconfig).

### Settings of your resources (RLX.UseConfig)

`RLX.UseConfig(tables, onChange)` lays the settings of your resource given through LS:MP (LSAdmin, Resources > your resource > Config; its `config` in `resources.json`; `config set -r <resource>`) over your own tables, with the rules above. Your files stay as they are.

```lua
-- shared/config.lua of your resource
ShopsConfig = { maxPerPurchase = 50 }
Shops = { { id = "superette", label = "24/7", items = { { name = "bread", price = 5 } }, coords = { ... } } }

-- server/main.lua
local function placeShops() ... end
RLX.UseConfig({ Shops = Shops, ShopsConfig = ShopsConfig }, function(key, value)
  placeShops() -- a setting changed in LSAdmin (value nil: the files' value is back)
end)
placeShops()
```

| In LSAdmin | Does |
| --- | --- |
| `ShopsConfig.maxPerPurchase` `20` | changes a value |
| `Shops.superette.label` `Corner shop` | changes a field of the shop whose id is `superette` |
| `Shops.superette.items` `[{"name": "water", "price": 2}]` | replaces its list |
| `Shops.mystore` `{"label": "My store", "items": [], "coords": [...]}` | adds a shop, its id `mystore` |

- The tables are changed in place: code that holds them sees the changes. Two settings that share one table (one list of items for two shops) change together: give each its own copy first.
- `onChange(key, value)` runs after each change made while running. It returns the number of settings laid at the start.
- `rlx doctor` lists them under the name of your resource, with the refused ones.
- Also in JavaScript (`RLX.UseConfig(objects, onChange)`, not a Promise). `rlx_shops` uses it: its shops are set from LSAdmin.

---

## Modules

Every part of the core turns off with one line, in `Config.Modules` (`rlx/shared/config.lua`): set it to `false`. A module that is off does nothing: no loop, no data, no message. Its functions do not fail either: they return `nil, "module_disabled:<module>"`, so the resources that use them can tell and adapt. A module missing from `Config.Modules` is on.

| Module | What it does | Its functions |
| --- | --- | --- |
| `inventory` | Items with weights and metadata, use, give, the grid and hotbar | `UseItem`, `GiveItem`, `RegisterUsableItem`, `OpenInventory`… |
| `weapons` | Weapons as items with a serial number, magazine and wear, or a simple list (`Config.Weapons`) | `RegisterWeapon`, `GetWeaponRegistration`, `GetWeaponState`… |
| `status` | Hunger, thirst, stress… changing over time | `RegisterStatus`, `GetStatus` |
| `licenses` | Permits and licenses | `RegisterLicense`, `HasLicense` |
| `death` | The death timer and the respawn at the hospital | `SetRespawnDelay`, `GetDeathInfo`, `Respawn` |
| `paycheck` | Automatic paychecks | — |
| `sleepers` | A character who leaves stays asleep in the world (needs `peds`) | `GetSleepers`, `RemoveSleeper` |
| `afk` | Time played, away from keyboard (`Config.Afk`) | `GetPlayerPlaytime`, `IsPlayerAfk` |
| `stashes` | Company stashes, trunks, gloveboxes, your own | `RegisterStash`, `OpenStash`… |
| `drops` | Items dropped on the ground become a bag (needs `stashes`) | `DropItem`, `GetDrops`, `GetNearbyDrop` |
| `crafting` | Recipes and workbenches | `AddRecipe`, `AddCraftingBench`, `Craft`… |
| `vehicles` | Owned vehicles, garages, persistence, keys and locks | `AddVehicle`, `SpawnOwnedVehicle`, `GiveVehicleKeys`, `SetVehicleLocked`… |
| `societies` | Company accounts | `GetSocietyMoney`, `AddSocietyMoney`… |
| `transactions` | Statements of the bank and company accounts (`Config.Transactions`) | `GetTransactions`, `GetSocietyTransactions`, `RegisterMoneyReason` |
| `banking` | Account numbers (IBAN) of characters and companies, bank cards (`Config.Banking`) | `GetIban`, `GetIbanOwner`, `IssueBankCard`, `GetBankCard`… |
| `shops` | Shops that sell to players or buy from them | `RegisterShop`, `OpenShop`, `BuyFromShop`, `SellToShop`… |
| `properties` | Homes: owners, keys, a private instance, a stash (`Config.Properties`) | `AddProperty`, `BuyProperty`, `EnterProperty`, `GivePropertyKey`… |
| `points` | Interaction points, markers, blips | `AddPoint`, `AddBlip`… |
| `targets` | Targeting options (shown by `rlx_target`) | `AddTarget`, `RemoveTarget` |
| `jobMenu` | The job menu (F6) | `RegisterJobAction` |
| `requests` | Requests to a player, accepted or refused | `RequestPlayer` |
| `world` | GTA's own world: wanted level, its police, NPC drops… (`Config.World`) | — |
| `instances` | Private dimensions | `CreateInstance`, `SetPlayerInstance`… |
| `props` | Objects placed for every player | `AddProp`… |
| `objects` | Living objects: kinds defined by resources, saved, streamed near the players, with a state and interactions (table `rlx_objects`) | `DefineObject`, `SpawnObject`, `SetObjectState`… |
| `peds` | NPCs placed by resources | `AddPed`, `PlayPedAnim`… |
| `seasons` | Seasons and a real layer of snow for everyone | `SetSeason`, `SetSnow`… |
| `decals` | Images projected on the world and vehicles | `AddDecal`… |
| `screens` | Live pages on walls and vehicles | `AddScreen`, `EmitScreen`… |
| `zones` | Zones watched by the server | `AddZoneTrigger`… |
| `routes` | Checkpoint routes (races, deliveries) | `StartRoute`… |
| `effects` | Effects, sounds, audio, objects held in hand | `PlayEffect`, `PlayAudio`, `AttachObject`… |
| `cinema` | Camera paths, dialogs with an NPC, countdowns | `PlayCamera`, `OpenDialog`, `ShowCountdown` |
| `cron` | Tasks at a time of day | `AddCron` |
| `photos` | The portrait of each character (`Config.Photos`) | `TakePhoto`, `GetCharacterPhoto` |
| `discord` | The card on the players' Discord profile (`Config.Discord`) | — |
| `spectate` | Watching a player, seeing their game (staff) | `SpectatePlayer`, `CapturePlayerView` |
| `logs` | Log files and Discord webhooks | `Log` |
| `reports` | Reports and tickets: `/report`, the staff answers (table `rlx_reports`) | `CreateReport`, `GetReports`, `ReplyReport`, `CloseReport`… |
| `adminCommands` / `playerCommands` | The built-in commands | — |

What is always there: accounts, characters, money (and `RLX.TransferMoney`), jobs and gangs, the [library](#the-library), [hooks](#hooks), [events](#events), [states and zones](#states-zones-net-events-instances-decals), the [interface](#interface-menus-inputs-progress) and the [commands](#commands) system.

`RLX.IsModuleEnabled(name)` tells a resource whether a module is on. To replace a module by your own resource, see [Replace a part](#replace-a-part).

---

## Languages

The language of the server is `Config.Locale` in `rlx/shared/config.lua`: `"en"` (English), `"fr"` (Français), `"es"` (Español), `"pt"` (Português, Brasil) or `"de"` (Deutsch). The framework and every bundled resource are translated in all five. Missing texts fall back to English.

- **Change any text without editing a resource**: `rlx/locales/custom.lua` (`CustomTexts`): the resource, the language, the key; or a config name under `labels`, by its English name. Updates never replace this file.
  ```lua
  CustomTexts = {
    rlx_police = { fr = { cuff = "Passer les menottes" } },
    labels     = { en = { ["Repair kit"] = "Toolbox" } },
  }
  ```
- **`rlx locales`** (server console): for every resource and language, the texts and config names still to translate. **`rlx locales <code> template`** writes one file per resource, ready to translate (what exists, and the English texts marked `TODO`), in the data folder of rlx: the start of a new language.
- **Plurals**: `"{1} {1|item|items}"` picks the singular or the plural after the number given as value 1, with the rules of each language (French and Portuguese: 0 and 1 are singular).
- **Numbers**: money and amounts use the separators of the language (`1,234` in English, `1 234` in French, `1.234` in Spanish, Portuguese and German). `RLX.FormatNumber(n, decimals)`.

**Every resource keeps its own texts, one file per language**, in its `locales/` folder:

```
rlx_bank/
├─ manifest.json        "server_scripts": ["@rlx/lib/rlx.lua", "locales/*.lua", "shared/config.lua", "server/main.lua"]
├─ shared/config.lua    settings only
├─ server/main.lua
└─ locales/
   ├─ en.lua            Locales = Locales or {}   Locales.en = { deposit = "Deposit", ... }
   └─ fr.lua            Locales = Locales or {}   Locales.fr = { deposit = "Déposer", ... }
```

- **Add a language**: copy `locales/en.lua` as `locales/de.lua` (or `es.lua`…), rename `Locales.en` to `Locales.de`, translate the values and keep the keys. `"locales/*.lua"` in the manifest loads the new file by itself. Do the same in each resource you use, then set `Config.Locale = "de"`.
- **The framework** follows the same rule: `rlx/locales/en.lua`, `rlx/locales/fr.lua` (every message, command help and parameter name).
- **Your own resource**: the same `locales/` folder, `"locales/*.lua"` right after `@rlx/lib/rlx.lua` in the manifest, then `local T = RLX.Translator(Locales)` and `T("hello", name)` (`{1}`, `{2}`… are replaced by the arguments).
- **Data labels** (items, jobs, shops, emotes, garages…) stay next to their data, as a plain text or one text per language:
  ```lua
  bread = { label = { en = "Bread", fr = "Pain" }, weight = 250 },
  ```
  The core resolves its own data; in your resource, call `RLX.Localize(MyConfig)` at the end of your config. A language missing from such a table is looked for in the resource's `Labels.<code>`, by the English name (`Labels.es = { ["Bread"] = "Pan" }` in `locales/es.lua`): translators never have to edit a config. Names sent to rlx (`RLX.RegisterItem`, jobs, points…) carry these translations too.
- `rlx_ipl` is standalone: its language is `IplConfig.locale` (set it like `Config.Locale`).

---

## LS:MP capabilities

LS:MP protects some server functions with **capabilities**: kicking a player, setting the clock or the weather, voice, moving players between dimensions, acting on entities created by another resource or on players' characters… A resource declares in its manifest the ones it uses, with a reason the server owner reads; the server grants exactly that list and refuses the rest.

Every RLX resource declares its own:

| Resource | Capabilities |
| --- | --- |
| `rlx` | `commands.execute`, `players.kick`, `players.control`, `entities.foreign`, `dimensions.manage`, `world.clock`, `world.weather`, `net.connect` (Discord webhooks) |
| `rlx_admin` | `commands.execute`, `players.kick`, `players.ban`, `entities.foreign` |
| `rlx_chat` | `commands.execute` |
| `rlx_voice` | `voice.manage` |
| `rlx_whitelist` | `players.whitelist` |
| `rlx_police`, `rlx_ambulance`, `rlx_basics`, `rlx_vehiclekeys` | `entities.foreign` |
| The others | none (`"capabilities": []`) |

Most of the work goes through `rlx` (your resource asks, `rlx` does it with its own capabilities): a resource that only uses `RLX.*` usually needs none.

**When one is missing.** The server owner can take a capability away (admin panel: Resources > *name* > Permissions). The functions that need it then fail in silence in the game, so every resource that loads `lib/rlx.lua` checks its list when it starts and says it once in the console:

```
[RLX] rlx_voice: not granted by the server, these features will not work: voice.manage (Proximity voice, radio…). Grant them in the admin panel: Resources > rlx_voice > Permissions.
```

**Your resource.** Declare the capabilities your server scripts use, with a reason (200 characters at most):

```json
"capabilities": { "players.kick": "Kicks the players who fail the entry test." }
```

`"capabilities": []` declares that it needs none. Always declare the key: without it, LS:MP gives a resource default rights instead of exactly what it uses. `RLX.CheckCapabilities()` runs the check again.

---

## Rights of the resources

A resource says what it needs to **change** in the game, and why. It then gets exactly that, and nothing else:

```lua
-- At the top of a server script
RLX.DeclareRights({
  money = "Players pay for their coffee",
  items = "Gives the coffee",
})
```

Without the right, the call does nothing and returns `nil, "right_missing:<right>"` (code `right_missing`), and the console says it once. A second declaration cannot add a right. Reading, menus, notifications, points, blips, props and commands need no right.

| Right | What it covers |
| --- | --- |
| `money` | Cash, bank and the other accounts, transfers, bank cards. |
| `items` | Inventories, weapons, crafting, purchases in shops, papers. |
| `vehicles` | Owned vehicles, keys, locks, spawning. |
| `characters` | Name, job, gang, metadata, clothes, licenses, statuses. |
| `players` | Position, revive, freeze, instance, animations, kick, disconnection. |
| `societies` · `properties` · `stashes` | Company accounts, homes, stashes. |
| `world` | Clock, weather, season, snow. |
| `registry` | Adding jobs, gangs, items, shops, recipes, accounts, statuses. |
| `hooks` | `RLX.AddHook`, `RLX.AddPlayerMethod`, `RLX.OverridePlayerMethod`. |
| `database` | `RLX.DB` and `tx.query`. |
| `staff` | Reports, spectating, player screenshots. |

**The server owner decides**, in the console or in the staff panel:

```
rlx rights                             every resource, and what it may do
rlx rights my_shop                     its reasons, and how often it uses each right
rlx rights refuse my_shop money        accept | refuse | reset, for one right or all of them
```

`Config.Rights.mode` chooses how strict the server is:

- `"open"` (default): a resource that declares nothing keeps every right, so resources written before this keep working. One that declares gets its list. You can refuse any right.
- `"strict"`: nothing without a declaration **and** your agreement. The console says which resources wait for you.

Your answers can also be written in `Config.Rights.resources` (`my_shop = { "money", "items" }`, `"all"` or `"none"`).

| Function | Returns |
| --- | --- |
| `RLX.DeclareRights(list)` | `true`, or `false` and the reason. `{ money = "why" }` or `{ "money", "items" }`. |
| `RLX.HasRight(right, resource?)` | May your resource (or this one) change it? `true`, or `false` and why. |
| `RLX.GetRights(resource?)` | `{ mode, resources = { { name, known, declared, rights } } }`, for a panel. Needs the right `staff`. |

**A resource cannot pass for another.** RLX checks with LS:MP which resource is calling; the library does it by itself. A call made under the name of another resource is refused and written in the console.

**What it does not stop.** This frames the calls made to RLX. A resource outside the sandbox (`"sandbox": false`) has access to the files and to the database without RLX, and a resource keeps the LS:MP functions its capabilities allow. Read what you install.

---

## Development mode: hot reload

LS:MP can reload a resource without restarting the server. In `server.cfg`:

```
Development=true      # never on a public server (it is then removed from the public list)
DevReload=auto        # a saved file reloads by itself; manual: announced, then "reload"
```

With `manual`: `reload rlx_shops` in the server console (or `reload` for everything that changed), `/reload` in F8, or the panel button. These are LS:MP developer commands: they live in the server console and the F8 console only (no script can run them, so `/reload` in the chat only explains it). Development console: `lua @rlx return #lsmp.getPlayers()`, `clua <player> <code>`, `/slua` in F8.

What RLX does to make it work:

- **A reloaded resource** (`rlx_shops`, yours...): its points, blips, items, hooks, targets, commands go with it and come back when it restarts, as usual.
- **`rlx` reloaded**: each resource using it remembered what it registered and **sends it again by itself** (points, blips, usable items, hooks, xPlayer methods, commands, targets, F6 actions, jobs, items, accounts...). Characters in game are saved just before, then **taken back** from the database (`rlx:playerResumed`, then `rlx:playerLoaded` as usual), without respawning. A player who was on the character screen goes back to it.
- **rlx client part reloaded**: the client gets its character back instead of asking for the character screen again.
- During the few milliseconds of the restart, a call to rlx answers `nil, "rlx absent"`.

For your resource: nothing to do if it goes through `RLX.*`. If you keep server state tied to players, listen to `rlx:playerLoaded` (it is emitted on resume too). The local event `rlx:replayed` (resource name) says a resource has finished sending everything again.

---

## JavaScript and TypeScript

`rlx` also exports a JavaScript library, `lib/rlx.js`, with the same names as the Lua one. It works on the server and on the client.

```json
{
  "dependencies": "rlx",
  "capabilities": [],
  "server_scripts": ["@rlx/lib/rlx.js", "server/main.js"]
}
```

```js
// server/main.js: RLX is a global (or: const RLX = require("@rlx/lib/rlx.js"))
lsmp.onClient("shop:buy", async (source, item) => {
  const xPlayer = await RLX.GetPlayer(source);
  if (!xPlayer) return;
  if (await xPlayer.removeMoney(5, "shop")) {
    await xPlayer.addItem(item, 1);
  } else {
    const err = RLX.GetLastError();              // { code: "not_enough_money", message }
    await xPlayer.showNotification(err.message, "error");
  }
});

RLX.RegisterUsableItem("donut", async (source, item) => { /* ... */ });
RLX.On("playerLoaded", (source) => { /* ... */ });
```

- Every function returns a **Promise**. A failure resolves to `null` or `false`, and `RLX.GetLastError()` gives `{ code, message }`. `RLX.Call("addMoney", …)` returns the whole answer `{ ok, value, error, code }`.
- `xPlayer` fields are read with `await xPlayer.get("job")`; `source`, `charId` and `citizenid` are there at once.
- Functions with a callback work as in Lua: `RegisterUsableItem`, `AddPoint`, `AddTarget`, `RegisterJobAction`, `AddCron`, `AddZoneTrigger`, `StartRoute`, `RegisterCommand`, `RegisterServerCallback`.
- **Hooks and xPlayer methods are for Lua resources**: they answer during the action, and JavaScript cannot answer in time. A JavaScript resource listens to the events instead.
- **TypeScript**: `rlx/types/rlx.d.ts` declares everything. Add it to your project, for example `/// <reference path="../../rlx/types/rlx.d.ts" />`, or list it in the `files` of your `tsconfig.json`.

---

## Developer tools

### Types for your editor

`rlx/types` describes every function of the API, the `xPlayer` object, the data of every hook, the events and the error codes. Your editor completes the names, shows the documentation on hover and checks the types.

- **Lua** (Visual Studio Code with the "Lua" extension): in the `.vscode/settings.json` of your workspace,
  ```json
  { "Lua.workspace.library": ["resources/rlx/types"] }
  ```
- **JavaScript and TypeScript**: `rlx/types/rlx.d.ts` ([JavaScript and TypeScript](#javascript-and-typescript)).

The types are built from the code and from this documentation: they always match the RLX you run.

### In the server console

| Command | What it does |
| --- | --- |
| `rlx doctor` | A check-up: the database, the saves and their journal, the rights waiting for your answer, the bridge between resources, the modules turned off, the facade resources, the LS:MP capabilities, player verification, the hooks registered, slow hooks, the calls to functions RLX does not have (a typo in a resource), the resources that need a newer RLX or still use old names, the settings taken from LS:MP (by RLX and by each resource with `RLX.UseConfig`) and the ones refused. |
| `rlx rights` | What each resource may do, and your answers ([Rights of the resources](#rights-of-the-resources)). |
| `rlx item <number>` | Where an item is now, and its life: created, moved, removed, by which resource ([The life of an item](#the-life-of-an-item)). |
| `rlx items check` | Reads every inventory and stash of the database and lists what is held twice. |
| `rlx compat` | For each resource: the RLX version it needs, its copy of the library, the old names it still calls and the unknown functions ([Versions and compatibility](#versions-and-compatibility)). |
| `rlx stats` | For each resource: its calls to RLX, its failures by [error code](#error-codes) and the average time (calls that wait for the player, like a menu or a progress bar, are left out of it). |
| `rlx profile` | Where RLX's time goes, per resource: the 10 heaviest calls to RLX (resource and function), hooks, waits for the database and requests of the players, with the 10 slowest queries. `rlx profile <resource>` for everything about one resource, `rlx profile reset` to start again. |
| `rlx trace <resource>` | Prints every call the resource makes to RLX, with its arguments, its time and its result. `rlx trace all` for every resource, `rlx trace off` to stop. |

A player with the permission `rlx.command.rlx` can type them in the chat too.

**Where RLX's time goes.** The Profiler tab of LSAdmin counts CPU time where the code runs: when a resource calls RLX, the time shows on `rlx`. `rlx profile` puts it back on the resource that asked, function by function, and adds what LSAdmin cannot see: the time each hook adds to the action it watches, and the wait for the database per resource (the library says which resource asks). It is always on, for a few table updates per call (`Config.Dev.profile = false` turns it off). The same data for your own dashboards: `RLX.GetProfile(resource?)` returns `{ seconds, calls, hooks, database, slowQueries, requests }`, heaviest first; `RLX.ResetProfile()` starts again. The staff panel (F9, Dev) shows the heaviest of each part.

```
RLX profile: the last 12 min 30 s (rlx profile reset starts again)
What resources ask RLX (time spent in RLX for them):
  rlx_garage         getVehiclesByOwner           412 x  380 ms  max 31 ms  33/min
Hooks (time added to the action they watch):
  my_inventory       canCarryItem                2210 x  96 ms  max 4 ms
Database (time waiting for the answers):
  rlx                   1300 queries  2400 ms  avg 1.8 ms  max 40 ms
  my_garage               40 queries  520 ms  avg 13.0 ms  max 120 ms
```

**Slow hooks and queries.** A hook runs during the action it watches: a slow one slows the whole action. One that takes longer than `Config.Dev.slowHookMs` (5 ms by default, `0`: never) is reported in the console, once a minute at most. So is a query to the database that takes longer than `Config.Dev.slowQueryMs` (250 ms by default), with its resource and its SQL.

---

## Versions and compatibility

**Say which RLX your resource needs**, at the top of a server script:

```lua
if not RLX.Require("0.32.0") then return end          -- an older RLX: said in the console, once
if RLX.HasFunction("CreateReport") then                 -- a function of a newer RLX
  RLX.CreateReport(source, { message = "..." })
else
  -- something else, without tickets
end
```

On a server that runs an older RLX, the console says it at start, with the version to install: `my_garage needs RLX 0.32.0 or later; this server runs 0.31.0. Update RLX`. `rlx doctor` and `rlx compat` say it too, and it is said again when `rlx` restarts. `"0.32"`, `">=0.32.0"` and `"^0.32.0"` are read the same way: this version or a later one. (Not in `manifest.json`: LS:MP warns about keys it does not know.)

| Function | Returns |
| --- | --- |
| `RLX.Require(version)` | `true` when this server runs that version or a later one, and the version it runs (`false, "0.31.0"`). |
| `RLX.HasFunction(name)` | `true` when RLX has this function on this side (`"CreateReport"` or `"createReport"`). |
| `RLX.GetVersion()` | `{ framework, lib }`. |

**Our promise to your resources.**
- A function, a hook or an event is **never removed or renamed without its old name still working**. A resource that calls an old name is told once in the console, with the new name, and `rlx compat` lists it: you have time to change it.
- A new version adds functions, fields, hooks and events. A field you did not ask for may appear in a table: do not treat an unknown field as an error.
- Error codes stay the same ([Error codes](#error-codes)): test the code, not the message.
- The CHANGELOG says at the top of each version what a resource must change, if anything.

Old names still answered: `setCoords` (`SetPlayerCoords`), `setInvincible` (`SetPlayerInvincible`), `pedPlayAnim` (`PlayPedAnim`), `screenEmit` (`EmitScreen`), `isAfk` (`IsPlayerAfk`), `getPlaytime` (`GetPlayerPlaytime`); on the client, `getPlayersInArea` (`GetPlayersInRadius`).

---

## Good to know

- **Copies.** What you get from RLX is a copy: changing `xPlayer.job` changes nothing, call `setJob`.
- **Threads.** Functions that wait (database, vehicles, companies, offline, menus and inputs, `SavePlayer`) are called from a handler (`lsmp.on`, `lsmp.onClient`, `lsmp.onCall`, an RLX command, an RLX point) or `lsmp.createThread`, never directly in a `setTimeout`. Otherwise they return `nil, "not in a coroutine"`.
- **Client.** Never trust what a client sends: check on the server (`RLX.GetPlayer(source)`, amounts, distances). Server points do it for you.
- **Saving.** Money, items, stashes, companies and homes: in the journal within a quarter of a second, in the database within two seconds. The position and the hunger: every `Config.SaveIntervalSeconds`, on disconnection and on stop. See [How RLX saves](#how-rlx-saves).
- **Blips.** Client `RLX.RemoveBlip` deletes the game blip (before LS:MP 0.7.2, where `removeBlip` had no effect, it hides it and reuses it). On the server, they are real server blips, really deleted.
- **Game deletions (client).** `deleteEntity`, `deleteObject`, `removeBlip` and the `set…AsNoLongerNeeded` natives take the handle as a plain argument, `deleteEntity(handle)`, and only act on what the calling resource created.
- **Tables given to LS:MP.** `lsmp` functions read a table as it is: a field that only a metatable's `__index` gives counts as absent. Pass plain `{ x = …, y = …, z = … }` tables.
- **Proximity queries.** Go through `RLX.GetClosestVehicle`, `RLX.GetEntitiesInRadius` and `RLX.IsSpotFree` rather than `lsmp.getClosestEntity` and `lsmp.getEntitiesInRadius`: they take any position form and keep working when LS:MP changes them.
- **Reading a vehicle on the server.** Since LS:MP 0.7.7 the server reads what the players' games report about a vehicle: `lsmp.getVehicleProperties` (colours, window tint, plate style), `lsmp.getVehicleMods`, `lsmp.getVehicleMod(vehicle, slot)`, `lsmp.getVehicleNumberPlateText`. They return `nil` while no player is near the vehicle. This comes from a player's game, which a cheater controls: never use it to decide who owns a vehicle. `RLX.GetVehiclePlate` returns the plate RLX gave the vehicle (meta `rlx:plate`), set by the server: keys, garages and trunks rely on it.
- **The player's vehicle (client).** Under LS:MP, `getVehiclePedIsIn(ped, false)` also returns the **last** vehicle, even on foot. Check `isPedInAnyVehicle(ped, false)` first, or use `RLX.GetCurrentVehicle()`.
- **Picker types.** `lsmp.selection` may report a vehicle as `"object"` and a map object without a type: ask the game (`getEntityType`, `isModelAVehicle`), as `rlx_target` does.
- **Minimap.** GTA draws it in a 16:9 zone in the center of the screen, even on ultrawide, and neither GTA nor LS:MP can move it. The RLX HUD aligns itself on it.
- **GTA replay.** LS:MP's Rockstar Editor grabs keys (F5/F6, Alt shows its help). Its natives (`REPLAY`, `RECORDING`) are blocked for resources, and disabling its controls has no effect: only LS:MP can turn it off. A resource can only hide its recording indicator, every frame (`lsmp.hud.hideReplayRecordingThisFrame`: `rlx_hud` does it).
- **Native names.** LS:MP uses the current names of the natives, for example `getControlInstructionalButtonsString`.
- **Natives that do not exist.** `GetVehicleFuelLevel`, `SetVehicleFuelLevel`, `GetVehicleCurrentRpm`... are not GTA natives, so LS:MP does not have them. `rlx_fuel` fuel is kept by the script (entity meta `rlx:fuel`).
- **Deleting an entity.** `lsmp.deleteEntity` returns a boolean; the reason of a failure is read with `lsmp.getLastError()` (`permission`: the resource lacks the `entities.foreign` capability).
- **Lua 5.5.** A `for` loop variable cannot be reassigned, and `global` is a reserved word.

---

# Reference

## How the API is named

Every function follows the same rules, so you can guess a name before looking it up:

| Word | Used for | Examples |
| --- | --- | --- |
| `Get` / `Set` / `Is` / `Has` | Read, change, ask | `GetPlayer`, `SetClock`, `IsDead`, `HasLicense` |
| `Register` | A definition that lives as long as the server: items, jobs, commands, usable items, stashes, job actions, key actions | `RegisterItem`, `RegisterCommand`, `RegisterStash` |
| `Add` / `Remove` | Something placed in the world or in a list, taken back later | `AddPoint`, `AddTarget`, `AddProp`, `AddPed`, `AddRecipe`, `AddCron` |
| `Show` / `Hide` | Something on screen | `ShowTextUI`, `ShowTimer`, `ShowKeyHints` |
| `Open` / `Close` | A window | `OpenMenu`, `OpenInventory`, `OpenStash`, `OpenDialog` |
| `Start` / `Stop`, `Play` / `Stop` | Something that runs; an animation, a sound, an effect | `StartRoute`, `PlayCamera`, `PlayAudio`, `StopAudio` |
| `Player` in the name | Acts on a player's character, given by `source` | `GetPlayerCoords`, `SetPlayerCoords`, `FreezePlayer`, `SetPlayerInvincible`, `SetPlayerInstance`, `IsPlayerAfk` |

- **Server and client.** On the server, a function about a player takes their `source` first. The same name on the client acts on the local player: `RLX.GetClosestPlayer(coords, maxDistance)` on the server, `RLX.GetClosestPlayer(maxDistance)` on the client.
- **Results.** A function returns its value, or `nil` (or `false`) and the reason. Its module turned off: `nil, "module_disabled:<module>"`. Every failure also has a stable code: `RLX.GetLastError()` ([Error codes](#error-codes)).
- **Other names.** `RLX.GetPlayerFromId` = `RLX.GetPlayer`, `RLX.GetPlayerFromIdentifier` = `RLX.GetPlayerFromCitizenId`, `RLX.ShowNotification` = `RLX.Notify`.

---

## Error codes

A function that fails returns `nil` (or `false`) and a message in the server's language, to show to the player. Its **code** does not change with the language or the wording: test the code, show the message.

```lua
local ok, message = xPlayer.removeMoney(500, "shop")
if not ok then
  local code = RLX.GetLastError()
  if code == "not_enough_money" then
    xPlayer.showNotification(message, "error")
  end
end
```

| Function | Returns |
| --- | --- |
| `RLX.GetLastError()` | The code and the message of the last call to RLX from your resource that failed; `nil` after a call that worked. |

The codes you will meet most:

| Code | When |
| --- | --- |
| `not_enough_money` · `not_enough_items` · `inventory_full` | The player cannot pay, has too few items, cannot carry more. |
| `invalid_amount` | An amount that is not a positive whole number. |
| `cmd_not_loaded` | The player has no character in game. |
| `nobody_near` | No player close enough. |
| `refused` | A hook blocked the action without giving a reason. A hook's own reason gives its code: `return false, "closed at night"` gives `closed_at_night`. |
| `module_disabled` | The function's module is off (`Config.Modules`). |
| `right_missing` | Your resource did not declare this right, or the server owner refused it ([Rights of the resources](#rights-of-the-resources)). |
| `unknown_function` | RLX has no function with this name (a typo, or a newer RLX). |
| `rlx_unavailable` · `no_coroutine` · `timeout` | `rlx` is not started; the function waits and was called outside a handler or a thread; no answer in time. |
| `exception` | An error inside RLX (written in the console). |

Messages meant for developers ("invalid coords", "unknown company: bar") give a code made from their text: `invalid_coords`, `unknown_company`. Every code is listed in `rlx/types` (`RLX.ErrorCode`).

---

## Server API

All these functions come from `lib/rlx.lua`. A function that fails returns `nil` (or `false`) and the reason.

### Players

| Function | Returns |
| --- | --- |
| `RLX.GetPlayer(source)` · `RLX.GetPlayerFromId(source)` | The `xPlayer`, or `nil` if the player has not chosen a character. |
| `RLX.GetPlayerFromCitizenId(cid)` · `RLX.GetPlayerFromIdentifier(cid)` · `RLX.GetPlayerFromCharId(id)` | The `xPlayer` in game. |
| `RLX.GetPlayers()` | List of `{ source, charId, citizenid, name, job, jobGrade, onDuty, gang }`. |
| `RLX.GetExtendedPlayers(key, value)` | `xPlayer`s, all or filtered (`"job"`, `"gang"`). |
| `RLX.GetPlayersByJob(job, onDutyOnly)` · `RLX.GetPlayersByGang(gang)` | `source`s. |
| `RLX.GetDutyCounts()` | `{ police = 3, ambulance = 1 }`: players on duty. |
| `RLX.GetPlayerCount()` | Characters in game. |
| `RLX.GetClosestPlayer(coords, maxDistance, exclude)` | `source, distance`. |
| `RLX.GetClosestVehicle(coords, maxDistance, dimension)` | `netId` or `nil`. |
| `RLX.GetEntitiesInRadius(coords, radius, { types, dimension })` | List of `netId`. |
| `RLX.IsSpotFree(coords, radius, dimension)` | `true` if no vehicle is in the way (spawn spots). |
| `RLX.IsPlayerLoaded(source)` | |
| `RLX.GetPlayersInRadius(coords, radius, exclude)` · `RLX.GetVehiclesInRadius(coords, radius)` | `{ { source, distance } }` · netIds, closest first. |
| `RLX.Cooldown(source, key, ms)` · `RLX.ResetCooldown(source, key)` | Anti-spam: `true`, or `false` and the remaining time (source `nil`: for the whole server). |
| `RLX.Notify(source, text, kind, ms)` · `RLX.NotifyAll(text, kind, ms, job)` | `kind`: `info`, `success`, `error`, `warning`. |
| `RLX.NotifyJob(job, text, kind, onDutyOnly, ms)` | Alerts a job (911 call, EMS); returns how many players were told. |
| `RLX.GetPlayerCoords(source)` · `RLX.SetPlayerCoords(source, coords, { heading, keepVehicle, findGround })` | The player's position; move them anywhere on the map, their vehicle too with `keepVehicle` (`lsmp.setPlayerWorldPosition`). |
| `RLX.FreezePlayer(source, yes)` · `RLX.SetPlayerInvincible(source, yes)` | No more control (cuffed, cutscene); invincible. |
| `RLX.PlayPlayerAnim(source, dict, clip, { flag, duration })` · `RLX.StopPlayerAnim(source)` | Animation decided by the server (handcuffs, frisk). |
| `RLX.GetClock()` · `RLX.SetClock({ hours, minutes, paused, msPerGameMinute })` · `RLX.SetClock(nil)` | Game time for everyone (like `/time`, kept across restarts). |
| `RLX.SetWeather(type, minutes)` · `RLX.SetWeather("auto")` | Weather for everyone. |
| `RLX.HasPermission(source, permission)` | LS:MP permission. |
| `RLX.Revive(source)` · `RLX.Logout(source)` | |
| `Config.Death.reviveAbove` | `true` by default. The game clears the area where a player is resurrected (NPCs, cars, objects around vanished on a revive). The player is brought back above the spot, then put down where they were: nothing around disappears. The RLX NPCs and props near are also put back at once (event `rlx:playerResurrected`). |
| `RLX.SetRespawnDelay(seconds)` · `RLX.SetRespawnDelay(seconds, source)` | Seconds before respawning at the hospital: for every next death (`nil`: back to `Config.Death.respawnSeconds`), or for this player's current death. The death screen counts again. `rlx_ambulance` uses it while a medic is on duty. |
| `RLX.GetDeathInfo(source)` | `{ dead, since, respawnIn, killer }` (seconds), or `{ dead = false }`. |
| `RLX.SavePlayer(source)` · `RLX.SaveAll()` | Wait for the database. |
| `RLX.UseItem(source, slot)` | Uses an item as if the player did. |
| `RLX.OpenSkinMenu(source, opts)` · `RLX.OpenInventory(source)` | Opens the appearance editor / the inventory for the player. |
| `RLX.GetVersion()` · `RLX.IsModuleEnabled(name)` · `RLX.GetConfig(key)` | |
| `RLX.Require(version)` · `RLX.HasFunction(name)` | [Versions and compatibility](#versions-and-compatibility). |

### Registries (while running, from any resource)

```lua
RLX.RegisterJob("taxi", {
  label = { en = "Taxi", fr = "Taxi" },
  defaultDuty = true,          -- on duty on connection
  society = true,              -- company account created automatically
  -- duty = false,             -- job without duty (always paid)
  grades = {
    { grade = 0, name = "driver", label = { en = "Driver", fr = "Chauffeur" }, salary = 80 },
    { grade = 1, name = "boss",   label = { en = "Boss", fr = "Patron" },      salary = 150, isBoss = true },
  },
})
RLX.RegisterGang("lost", { label = "The Lost", grades = { { grade = 0, name = "member", label = "Member" } } })
RLX.RegisterItem("donut", { label = "Donut", weight = 120, usable = true, close = true, description = "Sweet." })
RLX.RegisterAccount({ name = "crypto", label = "Crypto", starting = 0 })
RLX.RegisterStatus("drunk", { label = "Drunk", default = 0, max = 100, decay = 5, inverse = true, color = "#e0b0ff" })
RLX.RegisterLicense("pilot", "Pilot license")
RLX.RegisterSociety("bar", "The Bar", 0)
```

Reading: `RLX.GetJobs()`, `GetJob(name)`, `GetGangs()`, `GetGang(name)`, `GetItems()`, `GetItem(name)`, `GetAccounts()`, `GetStatuses()`, `GetLicenses()`, `GetShared()` (everything at once). Connected players get the changes right away.

### Usable items

```lua
RLX.RegisterUsableItem("donut", function(source, item)
  -- item = { slot, name, label, count, weight, metadata... }
  local xPlayer = RLX.GetPlayer(source)
  if xPlayer.removeItem("donut", 1, item.slot) then
    xPlayer.addStatus("hunger", 20)
  end
end)
```

The item must have `usable = true`. The framework does not remove it: you decide.

### Callbacks

```lua
-- server
RLX.RegisterServerCallback("bank:getBalance", function(source)
  return RLX.GetPlayer(source).getAccountMoney("bank")
end)
-- client
RLX.TriggerServerCallback("bank:getBalance", function(balance) print(balance) end)
local balance = RLX.Callback("bank:getBalance")   -- in a thread
```

These are `lsmp.onCall` / `lsmp.callServer`: always check what the client sends.

---

## The xPlayer object

Methods work with `.` and with `:`. Those that change something return `true`, or `false` and the reason.

### Fields

| Field | |
| --- | --- |
| `source`, `charId`, `citizenid`, `identifier` | Fixed. `citizenid` (8 characters) is the id to use in your tables. |
| `job`, `gang` | Read live: `.name`, `.label`, `.grade`, `.grade_name`, `.grade_label`, `.grade_salary`, `.isBoss`, `.onDuty`. |
| `accounts`, `inventory`, `metadata`, `loadout`, `licenses`, `statuses`, `vars` | Read live (copies). |
| `name`, `firstname`, `lastname`, `dob`, `sex`, `height` | Identity. |
| `coords`, `group`, `maxWeight` | Position `{x,y,z,heading}`, LS:MP group, max weight. |

### Methods

| Identity | |
| --- | --- |
| `getName()`, `getFirstName()`, `getLastName()`, `setName(firstname, lastname)` | |
| `getIdentifier()`, `getCitizenId()`, `getCharId()`, `getLsmpId()`, `getLicense()` | `getLicense()` = `"lsmp:<id>"`. |
| `getDob()`, `getSex()`, `getHeight()`, `isGuest()` | |

| Money | |
| --- | --- |
| `getMoney()`, `addMoney(n, reason)`, `removeMoney(n, reason)`, `setMoney(n, reason)` | `money` account (cash). |
| `getAccounts()`, `getAccount(name)`, `getAccountMoney(name)` | |
| `addAccountMoney(name, n, reason)`, `removeAccountMoney(…)`, `setAccountMoney(…)` | Integers ≥ 0; `remove` fails if the balance is not enough. |
| `getTransactions(account, limit)` | The last movements of an account (`"bank"` by default): [statements](#statements-and-transfers). |
| `getIban()` | Their account number ([IBAN](#account-numbers-and-bank-cards)). |

| Job, gang | |
| --- | --- |
| `getJob()`, `setJob(name, grade)`, `isOnDuty()`, `setDuty(bool)` | |
| `getGang()`, `setGang(name, grade)` | |

| Inventory | |
| --- | --- |
| `getInventory()`, `getItem(name)` · `getInventoryItem(name)`, `getItemCount(name)`, `getItemBySlot(slot)` | |
| `hasItem(name, n)`, `hasItem({ "a", "b" })`, `canCarryItem(name, n)` | |
| `addItem(name, n, metadata)`, `removeItem(name, n)`, `removeItem(name, n, metadata)`, `removeItem(name, n, slot)` | |
| `setItemMetadata(slot, md)`, `clearInventory()`, `getWeight()`, `getMaxWeight()`, `setMaxWeight(g)` | Weight in grams. |

| Statuses, licenses, weapons, vehicles | |
| --- | --- |
| `getStatus(name)`, `getStatuses()`, `setStatus(name, v)`, `addStatus(name, n)`, `removeStatus(name, n)` | |
| `getLicenses()`, `hasLicense(name)`, `addLicense(name)`, `removeLicense(name)` | |
| `getLoadout()`, `hasWeapon(weapon)`, `getWeaponAmmo(weapon)`, `addWeapon(weapon, ammo)`, `removeWeapon(weapon)`, `setWeaponAmmo(…)`, `addWeaponAmmo(…)`, `removeAllWeapons()` | `"pistol"` = `"WEAPON_PISTOL"`. |
| `getVehicles()` | Their vehicles (waits for the database). |
| `hasVehicleKeys(plate)` | Owner, or keys given to them ([keys](#vehicle-keys-and-locks)). |
| `getProperties()` | The [homes](#homes) they own or hold a key of (`owned` = `true` for their own). |

| Free data | |
| --- | --- |
| `getMeta(key)`, `setMeta(key, value)` (aliases `getMetaData`, `setMetaData`) | Saved. |
| `set(key, value)`, `get(key)` | Session: lost on disconnection. |
| `getSkin()`, `setSkin(table)` | For an appearance resource. |

| Misc | |
| --- | --- |
| `getCoords()`, `setCoords(x, y, z, heading)`, `isDead()` | |
| `showNotification(text, kind, ms)` · `notify`, `triggerEvent(name, ...)`, `kick(reason)` | |
| `getGroup()`, `hasPermission(permission)` | |
| `callOriginal(method, ...)` | The framework version of a replaced method. |

---

## Hooks

A hook runs **before** the action. It can let it happen (return nothing), block it (`return false, "reason"`) or change it (return the modified table).

```lua
RLX.AddHook("addMoney", function(data)
  if data.account == "black_money" and data.amount > 50000 then return false, "limit reached" end
end)

RLX.AddHook("paycheck", function(data)   -- double pay on weekends
  local d = os.date("*t")
  if d.wday == 1 or d.wday == 7 then data.amount = data.amount * 2; return data end
end)

RLX.AddHook("spawn", function(data)      -- spawn in their apartment
  if data.firstSpawn then data.position = { x = -269.4, y = -955.3, z = 31.2, heading = 205.0 }; return data end
end)
```

| Hook | Data |
| --- | --- |
| `addMoney`, `removeMoney`, `setMoney` | `source, account, amount, reason` |
| `setJob`, `setGang` | `source, job/gang, grade, oldJob/oldGang, oldGrade` |
| `setDuty` | `source, onDuty` |
| `addItem`, `removeItem` | `source, item, count, metadata (, slot)` |
| `addItemOffline`, `removeItemOffline` | `citizenid, item, count, metadata (, slot)`: a character who is not in game |
| `useItem`, `giveItem`, `giveMoney` | `source, item/target…` |
| `createCharacter`, `selectCharacter`, `deleteCharacter` | identity or `charId` |
| `spawn` | `source, charId, position, model, firstSpawn` (changeable: `position`, `model`) |
| `paycheck` | `source, account, amount, job, grade` |
| `respawn` | `source, position` |
| `playerConnecting` | `lsmpId, name, guest` (blocking = refusing the player) |
| `addLicense`, `removeLicense` | `source, license` |
| `addWeapon`, `removeWeapon` | `source, weapon (, ammo)` |
| `addVehicle`, `spawnVehicle` | `citizenid, model, plate…` |
| `addSocietyMoney`, `removeSocietyMoney`, `setSocietyMoney` | `society, amount, reason` |
| `openStash` | `source, stash, label` (blocking = closed stash: locks, keys…) |
| `stashDeposit`, `stashTake` | `source, stash, item, count` (changeable: `count`) |
| `jobAction` | `source, action, target` (F6 menu action) |
| `target` | `source, option, info` (targeting option) |
| `craft` | `source, recipe, count, bench` |
| `equipWeapon` | `source, item, serial, slot` |
| `dropItem` | `source, item, count, slot` |
| `sleeper` | `source, citizenid, coords` (false: no character asleep) |
| `vehicleRestore` | `plate, citizenid, model, place` (false: not put back) |
| `lockVehicle` | `source, netId, plate, locked` (an alarm, a broken lock…) |
| `buyItem`, `sellItem` | `source, shop, item, count, price, account` (changeable: `price`, `count`) |
| `enterProperty` | `source, property, force` |
| `buyProperty` | `source, property, price, account` (changeable: `price`) |
| `sellProperty` | `source, property, price` (changeable: `price`) |
| `givePropertyKey`, `removePropertyKey` | `property, target` (a `source` or a `citizenid`) |
| `changePropertyLocks` · `lockProperty` | `property` · `property, locked` |
| `transferMoney` | `source, from, to, amount, fee, account, toAccount, reason` (changeable: `amount`, `fee`, `reason`; `source` only when a player sends) |
| `giveVehicleKeys`, `removeVehicleKeys` | `source, plate (, temporary)` |
| `storeVehicle` | `plate, garage` (changeable: `garage`) |
| `setVehicleOwner` · `removeVehicle` | `plate, citizenid, oldOwner` · `plate` |
| `issueDocument` | `source, kind` (`"id"`, `"license"` with `license`, `"vehicle"` with `plate`, `"badge"`): blocking = no paper, for your own papers system |
| `issueBankCard` | `source, iban` |
| `revive` · `logout` | `source` |
| `teleport` | `source, coords, heading` (changeable: `coords`, `heading`; `RLX.SetPlayerCoords`) |
| `setInstance` | `source, dimension, withVehicle` (`dimension` 0: the normal world) |
| `setSkin` · `setOutfit` | `source, skin` · `source, outfit` (changeable; the outfit always comes as `{ components = { c11 = { d, t, c, l } }, props = { p0 = { d, t, c, l } } }`, `c` and `l` when the piece has a collection) |
| `setName` | `source, firstname, lastname, oldFirstname, oldLastname` (changeable: `firstname`, `lastname`) |
| `setStatus` | `source, status, value, old` (changeable: `value`; not called by the decay over time) |
| `runCommand` | `source, command, line`: a command typed by a player in the chat (blocking = refused, the player sees the reason) |
| `spawnObject` | `type, id, coords, heading, dimension, owner, state, resource` (changeable: `coords`, `heading`, `dimension`, `owner`, `state`; blocking = not placed) |
| `interactObject` · `removeObject` | `source, id, type, action` (blocking = refused, the player sees the reason) · `source, id, type` (`source` nil when a resource removes it) |
| `createReport` | `source, category, message, target, data` (changeable: `category`, `message`, `data`; `source` nil when a resource opens it; blocking = no ticket) |
| `claimReport` · `replyReport` · `closeReport` | `source, id, category` · `source, id, text, fromStaff` (changeable: `text`) · `source, id, note, byAuthor` (changeable: `note`) |

**Your own hooks**: any name with `:` is free. Your resource runs the hook, the others intercept it:

```lua
-- garage resource
local data, why = RLX.RunHook("garage:takeOut", { source = source, plate = plate, price = 100 })
if not data then return xPlayer.showNotification(why or "Not possible", "error") end
-- another resource
RLX.AddHook("garage:takeOut", function(d) if d.plate:sub(1, 3) == "VIP" then d.price = 0; return d end end)
```

Rules: a hook **must not wait** (no `lsmp.wait`, no database). It is served during the action. Hooks are for Lua resources (the console shows `synchronous bridge OK` at start).

---

## Events

Listen to them with `lsmp.on(name, fn)` (or `RLX.On("playerLoaded", fn)`, which adds the `rlx:` prefix).

### Server

| Event | Arguments |
| --- | --- |
| `rlx:playerLoaded` · `rlx:playerSpawned` | `source, charId (, citizenid)` |
| `rlx:playerResumed` | `source, charId, citizenid` (character taken back after a hot reload of rlx; `rlx:playerLoaded` is emitted too) |
| `rlx:playerLogout` | `source, charId, citizenid, reason`. The player is already removed: use `citizenid`. |
| `rlx:playerSaved` | `source, charId` |
| `rlx:characterCreated` / `rlx:characterDeleted` | `source, charId (, citizenid)` |
| `rlx:moneyChanged` | `source, account, balance, delta, reason` |
| `rlx:jobChanged` / `rlx:gangChanged` | `source, new, old` |
| `rlx:dutyChanged` | `source, onDuty` |
| `rlx:itemAdded` / `rlx:itemRemoved` | `source, item, count, metadata` |
| `rlx:itemUsed` · `rlx:itemGiven` · `rlx:inventoryCleared` | |
| `rlx:metaChanged` | `source, key, value` (statuses, licenses, weapons included) |
| `rlx:statusTick` | `source` (after each status decrease) |
| `rlx:licenseAdded` / `rlx:licenseRemoved` | `source, license` |
| `rlx:weaponAdded` / `rlx:weaponRemoved` / `rlx:weaponsCleared` | |
| `rlx:playerDied` | `source, killer` |
| `rlx:playerRespawned` · `rlx:playerRevived` | `source` |
| `rlx:vehicleAdded` · `rlx:vehicleSpawned` · `rlx:vehicleStored` · `rlx:vehicleRemoved` · `rlx:vehicleOwnerChanged` | `plate…` |
| `rlx:societyMoneyChanged` | `society, balance, delta, reason` |
| `rlx:stashOpened` · `rlx:stashClosed` | `source, stash` |
| `rlx:stashDeposit` · `rlx:stashTake` | `source, stash, item, count` |
| `rlx:stashChanged` | `stash` |
| `rlx:jobActionUsed` | `source, action, target` |
| `rlx:targetUsed` | `source, option, info` |
| `rlx:photoChanged` | `source, citizenid` |
| `rlx:offlineJobChanged` · `rlx:offlineMoneyChanged` | `citizenid…` |
| `rlx:offlineItemsChanged` | `citizenid, item, count, metadata` (`count` is negative when it was taken) |
| `rlx:playerVarChanged` | `source, key, value` (`set`) |
| `rlx:playerMethodRegistered` | `method, resource, replaces` |
| `rlx:registryChanged` | `kind, name` |
| `rlx:nameChanged` · `rlx:skinChanged` · `rlx:adminVehicle` | |
| `rlx:playerUnloading` | `source, reason`: the character is about to be saved and unloaded (leaving, `/logout`). **Last moment to write on it** (`xPlayer.setMeta`…): listeners run before the save. |
| `rlx:outfitChanged` | `source, name` (`RLX.SetOutfit`) |
| `rlx:pointMoved` | `id, coords, reset` (`/movepoint`) |
| `rlx:crafted` | `source, recipe, count, bench` |
| `rlx:routeEnded` | `source, resource, id, event, info` (a route of checkpoints ended: `finish` or `fail`) |
| `rlx:playerResurrected` | `source` (revived or respawned; the RLX NPCs and props around are back) |
| `rlx:playerAfk` | `source, afk` (`true` when they stop moving for `Config.Afk.minutes`, `false` when they move again) |
| `rlx:pedAdded` · `rlx:pedRemoved` | `id (, ped)` |
| `rlx:moneyTransferred` | `from, to, amount, account, fee` (`RLX.TransferMoney`; a citizenid or `society:<name>`) |
| `rlx:vehicleKeysChanged` | `source, plate, has` |
| `rlx:vehicleLockChanged` | `netId, plate, locked, source` |
| `rlx:shopBought` · `rlx:shopSold` | `source, shop, item, count, total, account` |
| `rlx:propertyEntered` · `rlx:propertyExited` | `source, id (, force)` |
| `rlx:propertyBought` · `rlx:propertySold` | `source, id, price` |
| `rlx:propertyOwnerChanged` | `id, owner, oldOwner` |
| `rlx:propertyKeysChanged` | `id, citizenid, has` |
| `rlx:propertyLocksChanged` | `id` (every older key stopped working) |
| `rlx:bankCardIssued` | `source, iban` |
| `rlx:propertyChanged` · `rlx:propertyRemoved` | `id` |
| `rlx:seasonChanged` · `rlx:snowChanged` | `season, old` · `snow` (`RLX.SetSeason`, `RLX.SetSnow`) |
| `rlx:objectSpawned` · `rlx:objectRemoved` | `object` · `id, type, object` ([Living objects](#living-objects)) |
| `rlx:objectStateChanged` · `rlx:objectUsed` | `id, type, changes, state` · `source, id, type, action` |
| `rlx:duplicateItem` | `uid, item, count, holder, other`: a copy was refused ([The life of an item](#the-life-of-an-item)) |
| `rlx:rightsChanged` | `resource`: the server owner answered ([Rights of the resources](#rights-of-the-resources)) |
| `rlx:reportCreated` · `rlx:reportUpdated` | `report` · `report, change` (`"claimed"`, `"reply"`, `"closed"`): the whole ticket ([Reports and tickets](#reports-and-tickets)) |

### Client

| Event | Arguments |
| --- | --- |
| `rlx:playerLoaded` | `playerData` |
| `rlx:playerResumed` | `playerData` (after a hot reload of rlx) |
| `rlx:playerLogout` | |
| `rlx:setAccountMoney` | `{ name, label, money }` |
| `rlx:setJob` / `rlx:setGang` | `new, old` |
| `rlx:inventoryChanged` | `stacks, weight, maxWeight` |
| `rlx:setMeta` | `key, value` (statuses, licenses, weapons…) |
| `rlx:notify` | `text, kind, ms` |
| `rlx:characterSelection` · `rlx:characterSelected` | `session` · `charId` |
| `rlx:applySkin` | `skin, sex` |
| `rlx:dead` · `rlx:alive` | `delay in s` · — |
| `rlx:ui:textui` | `text` or `nil` (only with `Config.TextUI = "ui"`) |
| `rlx:ui:keyhints` | key list or `nil` (only when the game cannot draw its key bar) |
| `rlx:inventory:open` · `rlx:inventory:close` | |
| `rlx:inventory:openStash` · `rlx:stashChanged` | `{ id, label, items, weight, maxWeight }` |
| `rlx:providerRegistered` | `kind, resource` |
| `rlx:propertyEntered` · `rlx:propertyExited` | `{ id, label, interior, spawn, stash, wardrobe, owner, access }` · `id` |
| `rlx:propertyChanged` | `id` (a home changed: owner, keys, lock) |
| `rlx:seasonChanged` · `rlx:snowChanged` | `season` · `snow` (the server changed them) |
| `rlx:sharedChanged` · `rlx:commands` · `rlx:keysChanged` · `rlx:settingChanged` | |

### Public meta (visible to every client)

`rlx:job` (by default): `{ name, label, grade, gradeLabel, onDuty }`, `rlx:gang`, `rlx:name` depending on `Config.PublicMeta`. Reading: `lsmp.getPlayerMeta(playerId, "rlx:job")`.

---

## Transactions

Several changes that make sense only together: `RLX.Transaction` does them all, or none.

```lua
local ok, why = RLX.Transaction(function(tx)
  tx.removeAccountMoney(source, "bank", 25000, "garage")
  tx.addVehicle(xPlayer.citizenid, "sultan")
  tx.addSocietyMoney("garage", 25000, "sale")
end)
if not ok then xPlayer.showNotification(why, "error") end
```

Not enough money, a full inventory, a hook that refuses, a database that says no: nothing is done, and `why` says what refused. The result is also saved in one piece: a server cut in the middle never keeps one half of it.

The function only **lists** the steps. RLX does them afterwards, in order, in one go: do not read the result of a step inside it. Return `false, "reason"` to give up. Call it from a handler or a thread, like everything that can wait for the database.

| Step | |
| --- | --- |
| `tx.addMoney(who, amount, reason)` · `tx.removeMoney(...)` | Cash. |
| `tx.addAccountMoney(who, account, amount, reason)` · `tx.removeAccountMoney(...)` | Any account. |
| `tx.addSocietyMoney(name, amount, reason)` · `tx.removeSocietyMoney(...)` | A company account. |
| `tx.addItem(who, item, count, metadata)` · `tx.removeItem(who, item, count, which)` | An inventory. |
| `tx.addStashItem(id, item, count, metadata)` · `tx.removeStashItem(id, item, count, which)` | A stash. |
| `tx.moveItem(from, to, item, count, which)` | The same item changes hands, with its metadata and its number. `from` and `to`: a `source`, a citizenid, or `"stash:<id>"`. |
| `tx.addVehicle(citizenid, model, opts)` · `tx.setVehicleOwner(plate, citizenid)` · `tx.removeVehicle(plate)` | Owned vehicles. |
| `tx.setPropertyOwner(id, citizenid)` | A home. |
| `tx.query(sql, params, { min = 1 })` | Your own table, in the same database transaction. `min`: fewer lines changed than this cancels everything. |

`who` is a `source` or a citizenid. With a citizenid, the character does not have to be in game: money and items go to their save, written with everything else ([Offline characters](#offline-characters)). On success, the second value holds `plate`, `plates` (vehicles added) and `queries` (`{ affectedRows, insertId }` for each `tx.query`). Hooks and events run as for the ordinary functions.

In JavaScript: `const { ok, value, error, code } = await RLX.Transaction((tx) => { tx.removeMoney(source, 500, 'shop'); tx.addItem(source, 'bread', 2); });`

---

## States, zones, net events, instances, decals

Building blocks for any system: a phone, houses, races, heists, a job. All of them come with `lib/rlx.lua`; nothing to install.

### States (shared values)

Small values every client sees (LS:MP meta), with change events.

```lua
-- Server
RLX.SetGlobalState("event", "carnival")
RLX.SetPlayerState(source, "phone", "555-0142")
RLX.SetEntityState(netId, "fuel", 0.75)

-- Both sides
local phone = RLX.GetPlayerState(playerId, "phone")
local off = RLX.OnStateChange("player", "phone", function(target, value, key, source) end)
off() -- stop listening
```

- `RLX.OnStateChange(scope, key, fn)`: `scope` is `"global"`, `"player"` or `"entity"` (or `nil`: all); `key` is one key (or `nil`: all). On the server, `source` is the player who wrote it (`nil` for a script).
- A client may write its own player and the entities it simulates (`RLX.SetPlayerState(myId, ...)`). **Never trust those values.**
- **Protected states:** keys starting with `rlx:` (job, plate, vehicle props, fuel, locks) are server-only. A client write is undone at once and logged (`security` category). Protect your own keys with `RLX.ProtectState("myres:")` on the server.
- States are not saved: they live as long as the player, the entity or the server session.

### Zones

Sphere, rotated box or polygon, with enter and exit. Checked by your resource itself: every 150 ms on the client, every 500 ms on the server for every player (or `interval`).

```lua
local zone = RLX.AddZone({
  type = "box", coords = { x = 215.0, y = -810.0, z = 30.0 }, size = { x = 10, y = 6, z = 4 }, heading = 30,
  onEnter = function(zone) RLX.ShowNotification("Welcome") end,
  onExit = function(zone) end,
  inside = function(zone) end,   -- client only: every frame while inside
  debug = true,                  -- client only: drawn in the world
})

-- type = "sphere": coords, radius
-- type = "poly": points = { { x, y }, ... }, minZ, maxZ
-- dimension = 12: only in that instance; data = {...}: your own data, kept on the zone
```

- On the server, `onEnter(source, zone)` and `onExit(source, zone)`, and `zone.players` holds `{ [source] = true }`.
- On the client, `zone.isInside` tells whether the player is in it.
- `zone:contains(coords)`, `zone:remove()`, `RLX.GetZone(id)`, `RLX.RemoveZone(id)`.
- A wrong definition returns `nil` and the reason: `RLX.AddZone({ type = "poly", points = { ... } })` with fewer than 3 points gives `nil, "poly: 3 points or more expected"`.

### Net events, checked

`RLX.RegisterNetEvent` replaces `lsmp.onClient` when a client event can change something. It does the checks everyone forgets.

```lua
-- Server
RLX.RegisterNetEvent("myshop:buy", { rate = 5, job = "police", onDuty = true }, function(source, item)
  local xPlayer = RLX.GetPlayer(source)
  ...
end)

-- Client
RLX.TriggerServerEvent("myshop:buy", "bread")
```

| Option | Default | Effect |
| --- | --- | --- |
| `rate` | `10` | Calls per second per player; the rest is dropped, and logged once. |
| `loaded` | `true` | A character must be in game. |
| `permission` | — | An LS:MP permission. |
| `job` / `gang` | — | A name or a list of names. |
| `onDuty` | — | With `job`: on duty only. |
| `minGrade` | — | The minimum grade. |

The handler runs in a thread (it may wait for the database), and an error does not stop the others. On the server, `RLX.TriggerClientEvent(name, target, ...)`, where `target` is a source, a list of sources, or `-1` for everyone.

### Instances

An instance is a private copy of the world (an apartment, a race, an interior), built on LS:MP dimensions. RLX hands out free ones so two resources never share one.

```lua
local id = RLX.CreateInstance({ name = "apartment_12", population = false, temporary = true })
RLX.SetPlayerInstance(source, id)   -- the vehicle they drive goes with them (false: alone)
RLX.LeaveInstance(source)           -- back to the normal world (0)
```

- `population = false`: no traffic and no pedestrians. `clientEntities = false`: players cannot create entities there. `temporary = true`: deleted once empty. `dimension = 25`: a fixed number.
- `RLX.GetPlayerInstance(source)`, `RLX.GetInstancePlayers(id)`, `RLX.GetInstance(id)` returns `{ id, name, players, ... }`, `RLX.GetInstances()`, `RLX.DeleteInstance(id)` sends everyone back.
- A resource's instances are deleted when it stops.
- Events: `rlx:instanceCreated` (`id, info`), `rlx:instanceChanged` (`source, id, from` on the server; `id, from` on the client), `rlx:instanceDeleted` (`id`).
- Client: `RLX.GetCurrentInstance()` returns the instance the player is in (`0` for the normal world).
- The first free dimension is `Config.InstanceFirstDimension` (1000 by default), so dimensions you number yourself stay below it.

### Decals

A decal is an image the game projects onto a wall, the ground, a vehicle or an object: a poster, a tag, a company logo on a car. It is lit like the world. LS:MP draws a decal on one client only; with RLX, every player sees it, including those who join later, and it follows its vehicle when the vehicle streams back in.

```lua
-- Server: a 2 x 1 m poster on the ground (the image is a file of YOUR resource)
local id = RLX.AddDecal({ image = "img/poster.png", position = { x = 215.0, y = -810.0, z = 29.7 }, width = 2, height = 1 })

-- On the left door of a vehicle (position and direction in the vehicle's space)
RLX.AddDecal({ image = "img/logo.png", entity = netId, position = { x = -0.95, y = 0, z = 0.3 },
  direction = { x = 1, y = 0, z = 0 }, width = 1.2, height = 0.6, depth = 0.6 })

RLX.UpdateDecal(id, { opacity = 0.5, rotation = 90 })   -- only what is given changes
RLX.RemoveDecal(id)
```

- Options: `position` (required), `direction` (into the surface; default straight down), `rotation`, `width`, `height` (0.01 to 50 m), `depth` (0.05 to 20 m), `color`, `opacity`, `longRange` (seen up to about 500 m instead of 60 m), `visible`, `dimension` (one instance only), `entity` (a vehicle or an object, not a ped).
- `image` is read on the server from your resource; `data` takes the bytes of an image instead. Each client receives an image once, however many decals use it.
- To find a point on a wall, use `lsmp.raycast` on the client: the hit position, and the reverse of the normal as `direction`.
- A resource's decals go when it stops; a vehicle's decals go with the vehicle. `RLX.GetDecal(id)`, `RLX.GetDecals(resource)`.
- Events: `rlx:decalAdded` (`id, decal`), `rlx:decalRemoved` (`id`).
- Limits of LS:MP: 21 different images shown at the same time on a client, nearest first.

### Clothes, synchronized scenes, view of a player (LS:MP)

Three things the LS:MP server does by itself, wrapped by RLX:

```lua
-- Clothes set by the SERVER for every player (uniform, prison clothes), not saved.
-- Tables by component work too: { [component] = { drawable, texture } }, prop -1 = none.
RLX.SetOutfit(source, { components = { [11] = { 55, 0 }, [4] = { 25, 0 }, [8] = { 58, 0 } }, props = { [0] = { 46, 0 } } })
RLX.ResetOutfit(source)   -- the character's own clothes again

-- A synchronized scene: several players (or entities) play their animation
-- together, aligned, the same on every screen (cuffing, handshake, CPR...).
local scene = RLX.PlaySyncScene({
  heading = 90.0, durationMs = 3600,   -- coords: those of the first participant by default
  participants = {
    { source = suspect, dict = "mp_arrest_paired", clip = "crook_p2_back_left" },
    { source = officer, dict = "mp_arrest_paired", clip = "cop_p2_back_left" },
  },
})
RLX.StopSyncScene(scene)

-- An image of what a player's game shows (a camera rendered in a frame they
-- do not see; no interface on it): data URL for a page, a Discord webhook...
local image, err = RLX.CapturePlayerView(source, { width = 960, height = 540, quality = 70 })
```

- `SetOutfit` uses the LS:MP server setters (`lsmp.setPedComponentVariation`, `setPedPropIndex`): the clothes are on the ped for everyone, even if the player's game misses an event.

**Clothes that survive clothing packs.** A drawable number (`55`) depends on the clothing packs the server streams and the order they load in: add a pack, and saved clothes can turn into other ones. Each piece can also carry its **collection** (`c`: the pack name, or its hash; `0` for the game's own clothes) and its index inside it (`l`, 0 to 254). These do not move. RLX uses them first, wherever a piece is put on a ped:

```lua
-- A uniform from an added pack: found again even if other packs move it.
RLX.SetOutfit(source, { components = { c11 = { d = 412, t = 0, c = "mp_m_police_pack", l = 3 } } })
```

| Function (client) | Returns |
| --- | --- |
| `RLX.StampClothes(skinOrOutfit)` | A copy with `c` and `l` added to every piece (`components.cN`, `props.pN`, `hair.style`), read on the local ped. Save it like this. `rlx_skin` does it before saving a skin. |
| `RLX.GetClothingRef(kind, slot, drawable)` | `{ c, l }` of a drawable on the local ped (`kind`: `"component"` or `"prop"`), or `nil`. |
| `RLX.GetClothingDrawable(kind, slot, entry)` | The drawable to wear for `{ d, t, c, l }`: the one of its collection, otherwise `d`. |

A piece without `c` and `l` works as before, by its number. Drawable numbers go up to 65535 with packs.
- Participants of a scene: `source` (a player) or `netId`, `dict`, `clip`, `blendIn`, `blendOut`, `flags`, `offset`; 1 to 8, within 50 m. `rlx_police` cuffs with one.
- `CapturePlayerView` takes a few frames plus the upload: call it from a thread. `rlx_admin` uses it (*See their game*, permission `rlx.admin.screen`).
- Also: `RLX.GetLocale()` on the server (`Config.Locale`).

### NPCs, held objects, effects and sounds

```lua
-- A persistent NPC (put back if deleted). Its behavior is an LS:MP AI intent:
-- kept by the server, applied again by whoever simulates the NPC.
local id = RLX.AddPed({
  model = "s_m_m_doctor_01", coords = { x = 308.0, y = -595.0, z = 43.3 }, heading = 70,
  behavior = "idle",                       -- idle, wander, guard, follow, flee, combat
  scenario = "WORLD_HUMAN_CLIPBOARD",      -- or anim = { dict, clip, flag }
  radius = 10, invincible = true, calm = true, frozen = false, weapon = nil,
})
RLX.UpdatePed(id, { behavior = "wander", radius = 20 })   RLX.PlayPedAnim(id, "mp_common", "givetake1_a")
RLX.RemovePed(id)   RLX.GetPed(id)   RLX.GetPeds(resource)   RLX.GetPedFromEntity(netId)

-- An object in a player's hand, seen by everyone, following their ped (8 at most per player).
local box = RLX.AttachObject(source, { model = "prop_cs_cardbox_01", bone = 28422, offset = { x = 0, y = 0.1, z = 0 }, rotation = { x = 0, y = 0, z = 0 } })
RLX.DetachObject(box)   RLX.DetachAllObjects(source)   RLX.GetAttachedObjects(source)

-- Particles and sounds for the players near (range in meters).
RLX.PlayEffect({ coords = c, asset = "core", name = "exp_grd_grenade_smoke", scale = 1.0, duration = 6000, range = 120 })
RLX.PlayEffect({ entity = netId, name = "ent_brk_sparking_wires", duration = 3000 })   -- on an entity
RLX.PlaySoundAt({ coords = c, name = "Bed", set = "WastedSounds", range = 40 })
RLX.PlaySoundFor(source, "CHECKPOINT_PERFECT", "HUD_MINI_GAME_SOUNDSET")              -- -1: everyone
RLX.SetWaypoint(source, { x = 215.0, y = -810.0, z = 30.7 })
```

NPC options: `invincible` (default true), `calm` (ignores shots and shoves, default true), `frozen`, `accuracy`, `hatesPlayers`, `run`, `target` (`follow`, `flee`, `combat`: a netId or `"nearestPlayer"`), `dimension`, `data`. On the entity: state `rlx:ped` = the id (an option of `RLX.AddTarget` can aim at one NPC: `ped = id`). A resource's NPCs and held objects go with it.

A held object is not a network entity: the server keeps the list on the player (meta `rlx:held`), and every player near creates the object in their own game and attaches it to the holder's hand once the game has fully built it (attaching a networked object could crash the game). Nothing to stream or to sync; the objects go when the player changes character or leaves.

### Routes of checkpoints

Deliveries, races, a driving school, a taxi fare. The **server** decides when a checkpoint is passed, from the player's real position: it follows the path between two checks, so a checkpoint crossed at full speed counts, and a client cannot pass them for itself. The player sees GTA's checkpoints (with the arrow to the next one), a blip and the GPS line, and a timer with `timeLimit`.

```lua
RLX.ShowCountdown(source, { seconds = 3, text = "GO" })   -- GTA's 3, 2, 1, GO (-1: everyone)
lsmp.wait(3000)
RLX.StartRoute(source, {
  id = "delivery",
  points = { { x = 120.0, y = -1300.0, z = 29.0 }, { x = 400.0, y = -1100.0, z = 29.0 } },
  radius = 6.0,          -- how close counts as passed
  kind = "ground",       -- ground, water, air, ring, flag
  vehicle = true,        -- only in a vehicle
  laps = 1, timeLimit = 300, blip = true, gps = true, color = { r = 240, g = 200, b = 80 },
}, function(source, event, info)
  -- "point" { index, total, lap, time }   "finish" { time } (ms)
  -- "fail" { reason }: time, stopped, replaced, died, left, unloaded
end)
RLX.GetRoute(source)    -- { id, index, total, lap, laps, time } or nil
RLX.StopRoute(source)
```

One route per player (a new one replaces it, `fail` "replaced"). Event `rlx:routeEnded` (`source, resource, id, event, info`).

### Crafting

Recipes turn items (and money) into other items, at a bench, anywhere, or from your own script. The server checks and swaps everything at once: if the result does not fit in the inventory, nothing has changed.

```lua
RLX.AddRecipe({
  id = "lockpick", category = "Tools",                   -- label: the result's label by default
  result = { item = "lockpick", count = 1, metadata = nil },
  ingredients = { scrap_metal = 2, tape = 1 },           -- consumed
  tools = { "screwdriver" },                             -- needed, kept
  money = { money = 50 },                                -- account = amount
  duration = 4000, anim = { dict = "mini@repair", clip = "fixing_a_ped" },   -- or scenario; prop = { model, bone, offset, rotation }
  skillCheck = { "easy", "medium" }, loseOnFail = false, -- failed: nothing made (loseOnFail: ingredients lost)
  job = "mechanic",                                      -- or { mechanic = 2 }
  bench = "workshop",                                    -- or { "a", "b" }; nil: every bench and RLX.Craft
  maxCount = 5,                                          -- the player is asked how many
})
RLX.AddCraftingBench({ id = "workshop", label = "Workbench", coords = c, radius = 1.5,
  job = nil, recipes = nil, blip = { sprite = 566, color = 47 }, point = true })   -- point: "[E] Workbench"

RLX.OpenCrafting(source, "workshop")          -- the menu (from a target, an item, a key...): pick, how many, bar, skill check
RLX.Craft(source, "lockpick", 2)              -- no interface: true, or false and the reason
RLX.CanCraft(source, "lockpick", 1)           -- true, or false and { reason, missing = { { label, have, need } } }
RLX.GetRecipes("workshop")   RLX.RemoveRecipe(id)   RLX.RemoveCraftingBench(id)
```

The menu greys out what the player cannot make and shows, for each recipe, what it takes and how many they have. Hook `craft` (`source, recipe, count, bench`: cancel, or change `count`); event `rlx:crafted` (`source, recipe, count, bench`). A resource's recipes and benches go with it.

### Asking a player

A card at the top of the screen, without stopping their game: they accept or refuse with two keys (actions `requestAccept` / `requestDeny`, **Y** / **N** by default, in the game's key settings; the number of requests waiting shows on the card). For giving keys, an invitation to a gang or a company, a trade, being carried, a duel.

```lua
local answer = RLX.RequestPlayer(target, { title = "Car keys", text = "John gives you the keys of his Sultan.", icon = "key", timeout = 15 })
-- true (accepted), false (refused), nil (no answer, left)
```

One card at a time per player: the next ones wait their turn (5 at most). It waits: call it in a handler or a thread.

### Your own sounds and music

Like interact-sound or xsound: any sound file you put in `rlx_ui/web/sounds/` (`.ogg`, `.mp3`, `.wav`), or an `https://` URL (a radio stream, a song). Positional sounds follow their source and fade with the distance, for everyone near.

```lua
RLX.PlayAudio(source, { sound = "notify.ogg", volume = 0.6 })                      -- for one player (your own file)
RLX.PlayAudio(-1, { sound = "lockpick.ogg", player = source, range = 10 })          -- follows a player, heard around
local id = RLX.PlayAudio(-1, { id = "bank_alarm", sound = "alarm.wav", loop = true,
  coords = { x = 150.0, y = -1040.0, z = 29.0 }, range = 60, volume = 0.8 })        -- or entity = netId
RLX.SetAudioVolume(id, 0.3)   RLX.StopAudio(id)
```

`rlx_ui` ships `alarm.wav` (a loop) as an example. For short interface sounds, the game's own are often better: `RLX.PlaySoundFor(source, "SELECT", "HUD_FRONTEND_DEFAULT_SOUNDSET")`. A loop for everyone is also played to players who join later. Without the `rlx_ui` page (or your own `ui` resource listening to `rlx:ui:audio`), nothing plays.

### Dialogs with a character, camera paths

```lua
-- The camera turns to the NPC's face, its name and what it says at the bottom of
-- the screen, the answers (click, keys 1-9, arrows + Enter; Escape closes).
local choice = RLX.OpenDialog(source, {
  ped = "mechanic",                       -- an RLX.AddPed id (or netId = n); its data.name is the title
  title = "Mechanic", text = "What can I do for you?",
  options = { { label = "Repair my car", value = "repair", icon = "car" }, { label = "Nothing" } },
})   -- "repair", 2 (no value: its number), or nil

-- Talk to one NPC only, with the target (Alt):
RLX.AddTarget({ id = "talk_mechanic", ped = "mechanic", label = "Talk", icon = "user" }, function(source)
  lsmp.createThread(function() local c = RLX.OpenDialog(source, { ped = "mechanic", text = "..." }) end)
end)

-- A camera path (intro, a property tour, a cutscene): waits until it ends.
local res = RLX.PlayCamera(source, {
  points = {
    { coords = { x = -75.0, y = -820.0, z = 330.0 }, lookAt = { x = -75.0, y = -820.0, z = 300.0 }, fov = 50, duration = 3000 },
    { coords = { x = -10.0, y = -760.0, z = 340.0 }, rotation = { x = -20.0, y = 0.0, z = 120.0 }, duration = 6000 },
  },
  blend = 800, ease = true, skip = true, hideHud = true,
})   -- true, "skipped" (Backspace) or false
```

On the client: `RLX.OpenDialog({ entity = handle, ... })`, `RLX.PlayCamera(def)`, `RLX.StopCamera()`, `RLX.ShowCountdown(def)`.

**Cinema mode.** With `hideHud` (the default), a camera path hides GTA's HUD and radar, and every RLX page too: the HUD, the chat, the notifications. For a film of your own, `RLX.SetCinemaMode(true)` (client) hides all of it until `RLX.SetCinemaMode(false)`; `RLX.IsCinemaMode()` tells whether it is on. The pages come back a moment after.

The example resource `rlx_basics` has all of it in one NPC: **`/guidedemo`** (`server/guide.lua`).

### Zones watched by the server

```lua
RLX.AddZoneTrigger({ id = "safe_pillbox", coords = { x = 298.0, y = -584.0, z = 43.0 }, radius = 60 }, function(source, event)
  if event == "enter" then RLX.Notify(source, "Safe zone", "info") end
end)
RLX.AddZoneTrigger({ id = "lot", box = { center = c, size = { x = 30, y = 12, z = 8 }, heading = 35 } }, fn)
RLX.AddZoneTrigger({ id = "turf", poly = { { x = 80, y = -1900 }, { x = 160, y = -1880 }, { x = 120, y = -1980 } }, minZ = 10, maxZ = 50, job = "ballas" }, fn)
RLX.GetPlayersInZone("lot")   RLX.IsPlayerInZone(source, "lot")   RLX.RemoveZoneTrigger("lot")
```

Checked every second **on the server**, from the players' real positions: a client cannot fake it. Options: `dimension`, `job` (only the players of a job). A player who leaves the server leaves the zone (`exit`).

### Time played and AFK

- `RLX.GetPlayerPlaytime(source)` / `xPlayer.getPlaytime()` → `{ total, session }` in seconds (metadata `playtime`, counted every minute and when the player leaves).
- `RLX.IsPlayerAfk(source)` / `xPlayer.isAfk()`: has not moved for `Config.Afk.minutes` (10). Event `rlx:playerAfk` (`source, afk`). `Config.Afk.kick = true` kicks after `kickMinutes` (warned first; permission `rlx.afk.bypass`: never). Both show in the staff panel.

### Spectating

```lua
RLX.SpectatePlayer(watcher, target)   -- the watcher's camera follows the target, live
RLX.StopSpectating(watcher)           -- (or the watcher presses Backspace)
RLX.GetSpectating(watcher)            -- the target, or nil
```

The watcher turns around the target with the mouse and comes closer or moves away with the wheel. Their own character waits frozen out of sight under the target (in the target's instance), so the game keeps everything around loaded; it goes back to its place at the end, and it is saved at that place meanwhile (even if they leave). Events `rlx:spectateStarted`, `rlx:spectateStopped` (`watcher, target`). `rlx_admin` uses it (*Watch live*).

### Screens in the world

A web page of **your** resource (HTML, a video, a live dashboard, a scoreboard...) shown on a wall, a sign, the ground or a vehicle, **for every player, live**: LS:MP renders the page into a texture (3D browser) and the game projects it like a decal, lit like the world.

```lua
local id = RLX.AddScreen({
  page = "screens/tv.html",                  -- in your resource's webui folder (or url = "https://...")
  position = { x = 441.0, y = -982.0, z = 31.5 },
  direction = { x = 0, y = 1, z = 0 },       -- into the wall (straight down by default: the ground)
  width = 3.2, height = 1.8,                 -- meters
  resolution = { 1280, 720 }, fps = 30,
  distance = 40,                             -- the page opens only within this distance
  -- entity = netId: on a vehicle or an object (position and direction in its space)
})
RLX.EmitScreen(id, "wanted", { name = "John Doe", reward = 5000 })  -- to the page: lsmp.on("wanted", ...)
RLX.RemoveScreen(id)
```

- Each player opens the page only near the screen, and closes it when they move away: a screen costs nothing far away. LS:MP allows 4 open 3D pages per resource on a player's machine.
- The last value sent for each event name is kept and given to a page opened later: a player who arrives sees the same thing as the others.
- Nothing to write on the client: `lib/rlx.lua` opens and projects the page in your resource by itself (an LS:MP 3D page can only show its own resource's pages).
- Example to copy: `rlx_basics` (`/screendemo` puts a live screen on the wall you look at: game time, players online, announcements; `server/screen.lua`, `web/screen.html`).

### Scheduled tasks

At the server's real time, like a cron (server):

```lua
RLX.AddCron({ id = "taxes", hour = 12, minute = 0 }, function(info) end)   -- every day at 12:00
RLX.AddCron({ id = "half", minute = 30 }, fn)              -- every hour at :30
RLX.AddCron({ id = "weekly", weekday = 7, hour = 20 }, fn) -- Sundays at 20:00 (1 = Monday)
RLX.AddCron({ id = "q", every = 15 }, fn)                  -- every 15 minutes
RLX.RemoveCron("q")
```

`info = { year, month, day, hour, minute, weekday }`. Each minute runs once; a resource's tasks go when it stops and come back after a hot reload of rlx.

### Ragdoll

- Client: `RLX.Ragdoll(ms, { velocity = { x, y, z }, direction = { x, y, z }, type = 0 })`. RLX checks frame by frame that the game took it. If the game refuses, the server applies it (`lsmp.setPedToRagdoll`).
- Server: `RLX.RagdollPlayer(source, ms, opts)`.
- `RLX.IsRagdoll()` on the client.
- Players: **G** falls down, **G** again gets up (only the ragdoll timer is renewed meanwhile, so the body does not jolt), or `/ragdoll`. The key is the `ragdoll` action (game settings).

---

## Seasons and snow

A real layer of snow on the ground, the roads and the roofs, **the same for every player**: feet and wheels leave tracks in it, it falls and melts slowly, and a player who arrives later sees it as it is. It is drawn by LS:MP (`lsmp.snow`, GTA V Enhanced); the server only decides. With it comes the game's own snow: white ground and snowy footsteps.

**Seasons.** A season sets the snow and the weather. `Config.Seasons.list` gives each one `snow` (true or false), `depth` (in meters, 0.03 to 0.8) and `weathers`: a list of game weathers that take turns, one every `weatherMinutes`, instead of the LS:MP cycle (winter: `XMAS`, `SNOWLIGHT`, `CLOUDS`, `CLEAR`). Add your own seasons to the list.

- **Manual** (`Config.Seasons.mode = "manual"`): `/season winter`, the staff panel (F9, *Server*) or `RLX.SetSeason`. Kept across restarts.
- **Calendar** (`mode = "calendar"`, or `/season auto`): the real date picks the season (`Config.Seasons.calendar`, months of the northern hemisphere), checked every minute.
- `/weather` still works: the season leaves the weather alone for the time given (or until `/weather auto`).

| Function | What it does |
| --- | --- |
| `RLX.SetSeason(name, seconds)` | The season for everyone: `"winter"`, `"spring"`, `"summer"`, `"autumn"`, `"none"` (the world as GTA draws it) or `"auto"` (calendar). `seconds`: time for the snow to fall or melt (`Config.Seasons.transitionSeconds`, 120). |
| `RLX.GetSeason()` | The season (`"winter"`...); on the server, also the mode (`"manual"` or `"calendar"`). |
| `RLX.GetSeasons()` | The names of `Config.Seasons.list`. |
| `RLX.SetSnow(snow, seconds)` | The snow, whatever the season: `true`, `false`, or `{ enabled, native, layer, depth, coverage, tracks }` (`native`: the game's own snow too; `layer`: false for the game's own snow only; `coverage`: 0 bare ground to 1 full layer; `tracks`: feet and wheels mark it). Only what you give changes. |
| `RLX.GetSnow()` | `{ enabled, native, depth, coverage, tracks }`; on the client, also whether this game can draw the layer. |
| `RLX.ClearSnowTracks()` | Fresh snow: the tracks of every player are erased. |

```lua
-- A snowstorm event: 40 cm of snow falling in 5 minutes, then fresh snow at dawn.
RLX.SetSnow({ enabled = true, depth = 0.40 }, 300)
RLX.AddCron({ hour = 6, minute = 0 }, function() RLX.ClearSnowTracks() end)

RLX.On("seasonChanged", function(season, old)
  if season == "winter" then RLX.Notify(-1, "Winter is here.", "info") end
end)
```

**Frame rate.** The layer is drawn by the graphics card: on a mid-range card it costs about a third of the frames per second, whatever its depth (the game's own snow and the winter weathers cost almost nothing). The server chooses for everyone, so that every player sees the same snow and the same tracks (what RP needs): a season with `layer = false` (or `RLX.SetSnow({ layer = false })`) gives the light snow to everyone. A server that puts frames first can let each player choose: `Config.Seasons.playerChoice = true`, then `/snowlayer off` keeps the game's own snow without the layer, on that player's screen only, kept with their account.

Events `rlx:seasonChanged` (`season, old`) and `rlx:snowChanged` (`snow`), on the server and on the client. The layer needs GTA V Enhanced 1.0.1158.16; on a game that cannot draw it, the player still gets the game's own snow.

---

## Props, aim and placement

### Props (objects placed for every player)

A prop is a networked object created by the server, **frozen, unbreakable and kept**: a car does not move nor break it (each client protects it as it streams in), it never despawns, and RLX puts it back within 10 s if something deletes it. Furniture, a road block, a market stall, a drug lab, map additions without an MLO.

```lua
-- Server
local id, netId = RLX.AddProp({ model = "prop_barrier_work05", coords = { x = 215.0, y = -810.0, z = 29.7 }, heading = 90 })
RLX.AddProp({ id = "stall_1", model = "prop_gazebo_02", coords = c, rotation = { x = 0, y = 0, z = 45 },
  frozen = true, dimension = 0, data = { owner = xPlayer.citizenid } })

RLX.UpdateProp(id, { coords = c2, heading = 180 })   -- only what is given changes
RLX.RemoveProp(id)
```

- Options: `model` and `coords` (required; the base of the model, or its origin with `noOffset = true`), `heading` or `rotation`, `frozen` (default `true`), `breakable` (default `false`: `true` lets the game break it, like a real barrier), `dimension` (an instance), `data` (yours, kept with the prop), `id` (yours, or one is made).
- `RLX.GetProp(id)`, `RLX.GetProps(resource)`, `RLX.GetPropsInRadius(coords, radius, dimension)`, `RLX.GetPropFromEntity(netId)`. The entity carries the state `rlx:prop` (its id): with `RLX.AddTarget` on its model, a prop becomes usable (sit on the bench, open the stall).
- A resource's props go when it stops. They are **not saved**: keep them in your database and add them again at start (`RLX.AddProp` with the same `id` replaces).
- Events: `rlx:propAdded` (`id, prop`), `rlx:propRemoved` (`id`).


**Kept across restarts:** `persist = true` saves the prop (in the storage of `rlx`); it comes back by itself when the server starts, and stays when its resource stops. `RLX.RemoveProp` forgets it. An option of `RLX.AddTarget` can aim at one prop: `prop = "stall_1"`.
### Aim, entity center, outlines (client)

```lua
local hit = RLX.RaycastCamera(10.0)   -- { hit, position, normal, entity, type, netId, model, distance }
local entity, info = RLX.GetAimedEntity(8.0, { types = { "vehicle", "object" } })   -- info = { type, netId, model, position, distance }
local center = RLX.GetEntityCenter(entity, info.model)   -- the middle of its model: a door's center, not its hinge

RLX.Highlight(entity, { color = "#3d8bff", width = 3 })   -- or mode = "fill" / "dashed"
RLX.Unhighlight(entity)
RLX.ClearHighlights()
```

- The ray starts from the camera actually drawn (noclip and scripted cameras included).
- **Never call `getEntityModel` on a handle from a raycast**: on some entities (without model information) it crashes the game, and `doesEntityExist` does not protect you (LS:MP documentation). Use `info.model`: it comes from the entity when it is networked, otherwise from the LS:MP picker, so it can be `nil` for one frame. `RLX.GetEntityModelSafe(entity)` does the same for any handle.
- Outlines belong to the resource that draws them and go when it stops. LS:MP draws 32 at most for all resources: take them down when done.

### Placement mode (client)

The player places an object themselves: a ghost follows the aim (green outline in range, red too far), the **wheel** turns it (Shift: fast), **PgUp / PgDn** raise or lower it, **E** places it, **Backspace** cancels.

```lua
-- Client (in a thread: it waits for the player)
local spot = RLX.PlaceObject("prop_tool_bench02", { maxDistance = 6 })
if spot then lsmp.emitServer("myres:place", spot) end

-- Server: check, then place it exactly where the ghost stood
RLX.RegisterNetEvent("myres:place", function(source, spot)
  local xPlayer = RLX.GetPlayer(source)
  if not xPlayer or xPlayer.getItemCount("workbench") < 1 then return end
  xPlayer.removeItem("workbench", 1)
  RLX.AddProp({ model = "prop_tool_bench02", coords = spot.coords, rotation = spot.rotation, noOffset = true })
end)
```

- Options: `maxDistance` (8 m), `heading` (start), `rotateStep` (5°), `height = false` (no PgUp / PgDn), `ground = false` (the model's origin on the aimed point instead of its bottom).
- Returns `{ model, coords, heading, rotation, noOffset = true }`, or `nil` (cancelled, unknown model). **It places nothing by itself**: the ghost goes away and your resource decides (the server creates the prop with `RLX.AddProp`, as above). `RLX.IsPlacing()` tells whether a placement runs. The server always checks the distance and the item: the client is never trusted. `rlx_police` (F6 > Road objects) is a complete example.
- `Config.TracePlacement = true` (rlx/shared/config.lua) writes each step of the placement mode in the server console (`[RLX] placement #<player>: ...`): if the game ever crashes, the last line says where. Leave it `false` otherwise.

### Server: the vehicle of a player

`local netId, seat = RLX.GetPlayerVehicle(source)`: the vehicle the player sits in and their seat (`0` = driver); `nil` on foot.

---

## Living objects

A **kind of object** is described once; RLX does the rest: it saves every object, makes it exist only near the players, shares its state live with them, shows its interactions in the targeting (checked again by the server), changes its model with its state, and runs your code over time. A planter, a campfire, a vending machine, a trap, furniture, a workbench, a speed camera: about thirty lines each.

```lua
RLX.DefineObject("planter", {
  label = { en = "Planter", fr = "Jardinière" },
  model = "prop_pot_plant_01a",
  stages = { { when = { growth = { min = 100 } }, model = "bkr_prop_weed_lrg_01a" } },  -- another model when ripe
  state = { growth = 0, water = 50 },                                            -- every new planter starts so
  maxPerOwner = 5,
  every = { minutes = 1, run = function(obj)                                     -- here, for every planter
    if obj.state.water > 0 then obj:set({ growth = math.min(100, obj.state.growth + 5), water = obj.state.water - 5 }) end
  end },
  interactions = {
    { id = "water", label = "Water", item = "water", consume = true, when = { water = { max = 80 } },
      run = function(obj, xPlayer) obj.state.water = 100 end },
    { id = "harvest", label = "Harvest", when = { growth = { min = 100 } }, ownerOnly = true,
      run = function(obj, xPlayer) xPlayer.addItem("tomato", 3); obj:remove(xPlayer.source) end },
  },
})

-- A player plants one (from a usable item, a shop, a command...):
local id = RLX.SpawnObject("planter", coords, { owner = xPlayer.citizenid, heading = 90.0 })
```

`rlx_basics` has a complete one: a hemp plant (`rlx_basics/server/plants.lua`) that a player plants from a seed in the inventory, waters, watches grow in three stages and harvests.

**How it works.**
- Every object lives in the database (table `rlx_objects`) and in memory. It exists as a game entity only while a player of its dimension is closer than its `range`: thousands of objects cost nothing while nobody is around.
- Its **state** is a small table of plain values (texts, numbers, booleans, tables). Only the server changes it; every player around receives it at once (on the entity).
- An **interaction** shows in the targeting (Alt) only on the objects of its kind where its `when` matches the state, for the players who meet its `job`, `gang` and `item`. The server checks all of it again, then runs your function.
- The functions of a definition stay in your resource. RLX calls them with a **live object**: `obj.state.water = 100` changes the object for everyone.

**The definition.**

| Field | |
| --- | --- |
| `model` | The model (name or hash). |
| `stages` | `{ { when, model } }`: the first one whose `when` matches the state gives the model. |
| `state` | The state of a new object. |
| `label` | Its name (text or `{ en, fr }`), for the staff panel. |
| `interactions` | `{ { id, label, description, icon, distance, order, job, gang, onDuty, item, consume, ownerOnly, when, run } }`. `consume = true` takes one `item`; `ownerOnly`: only its owner (`owner` = their citizenid). `run(obj, xPlayer, source)`. |
| `every` | `{ seconds or minutes, run(obj) }`: run for every object of the kind (5 seconds at least), even with nobody around. |
| `onSpawn` · `onRemove` | `onSpawn(obj)` when one is placed; `onRemove(snapshot)` when one is removed. |
| `range` | Metres (`Config.Objects.range`, 120). |
| `persist` | `false`: not saved (gone after a restart). |
| `maxPerOwner` | How many objects of this kind one owner may have. |
| `frozen` · `breakable` · `noOffset` | Like a prop ([Props](#props-objects-placed-for-every-player)): frozen and unbreakable by default. |

`when`: every field must match. A value (`lit = true`), `{ min = 10, max = 50 }` for a number, or a list of values (`stage = { "a", "b" }`).

| Function (server) | |
| --- | --- |
| `RLX.DefineObject(name, def)` | A kind of object (letters, digits, `_`, `-`). Defined again: replaced. It goes with its resource; its saved objects wait for it. |
| `RLX.SpawnObject(kind, coords, opts)` | Places one. `opts`: `id`, `heading`, `rotation`, `dimension`, `owner`, `state` (over the defaults), `data` (fixed information), `persist`. Returns its id. |
| `RLX.GetObject(id)` · `RLX.GetObjectFromEntity(netId)` | A live object: `{ id, type, coords, heading, dimension, owner, state, data, netId }`, and `obj:set(changes)`, `obj:move(coords, heading, dimension)`, `obj:remove(by)`, `obj:refresh()`. |
| `RLX.GetObjects(filter)` | Live objects. `filter`: `type`, `owner`, `dimension`, `coords` + `radius` (closest first), `limit`. |
| `RLX.SetObjectState(id, changes)` · `RLX.SetObjectState(id, key, value)` | Changes the state (a key set to `nil` is removed). |
| `RLX.MoveObject(id, coords, heading, dimension)` · `RLX.RemoveObject(id, by)` | |
| `RLX.GetObjectTypes()` | `{ name, resource, label, count, interactions }`. |

On the client, `RLX.GetObjectFromEntity(netId)` gives `{ id, type, state, netId }` of an object near the player, and the local event `rlx:objectChanged` (`netId, id, type, state`) follows its state: for your own window or effects. JavaScript resources have the same functions (`await RLX.SpawnObject(...)`, `RLX.DefineObject` with `run` functions).

`Config.Objects`: `range` (120 m), `spawnPerTick` (40 entities a second at most), `saveSeconds` (5: changes are saved in one go), `max` (20000), `maxStateBytes` (8192: a bigger state is reported). The staff panel (F9, Dev) lists the kinds and their number of objects, goes to the closest of a kind and removes the closest object.

Good to know: the state goes to every player around: keep it small, put fixed information in `data`. A non-saved object (`persist = false`) goes with its kind when its resource stops. Some game models are never built in the players' games when the server creates them (`prop_hobo_stove_01`, `prop_plant_01a`...): RLX asks the players' games and reports such a model once in the console and in `rlx doctor`; pick another one. A model that floats or sinks: try `noOffset = true` (placed by its origin, not by the bottom of its box).

---

## Interface: menus, inputs, progress

On the client, or from the server with the `source` first. These functions wait for the player's answer: call them in a handler or a thread.

```lua
-- Menu (keyboard ↑ ↓ Enter Backspace, or mouse; submenus)
local choice = RLX.OpenMenu(source, {
  title = "Garage", subtitle = "Pillbox",
  items = {
    { label = "Take out a vehicle", value = "out", description = "..." },
    { label = "Store", value = "store", rightLabel = "free" },
    { label = "Options", submenu = { title = "Options", items = { { label = "Rename", value = "rename" } } } },
    { label = "Closed", disabled = true },
  },
  -- keepInput (default true, UIConfig.menusKeepControl): the player keeps the
  -- game (walking, driving, looking around); the menu is driven with the arrows,
  -- Enter and Backspace or Escape. keepInput = false: mouse and keyboard.
})

-- Input: text, number, password, textarea, select, checkbox
local values = RLX.Input(source, {
  title = "Transfer",
  fields = {
    { name = "amount", label = "Amount", type = "number", min = 1, max = 100000, required = true },
    { name = "account", label = "From", type = "select", options = { { label = "Bank", value = "bank" }, { label = "Cash", value = "money" } } },
    { name = "note", label = "Reason", type = "textarea" },
  },
})   -- { amount = 250, account = "bank", note = "..." } or nil

local ok = RLX.Confirm(source, { title = "Sell?", text = "For 500 $" })

-- Progress: animation (or scenario), objects in the hand (seen by everyone), blocked controls, X to cancel.
-- Cancelled too by death or a fall. -> true (finished) | false (cancelled)
if RLX.ProgressBar(source, {
  label = "Taking notes", duration = 5000,
  anim = { dict = "missfam4", clip = "base", flag = 49 },          -- or scenario = "WORLD_HUMAN_CLIPBOARD"
  prop = { model = "p_amb_clipboard_01", bone = 36029, offset = { x = 0.16, y = 0.08, z = 0.1 }, rotation = { x = -130.0, y = -50.0, z = 0.0 } },
  disable = { move = true, car = true, combat = true }, canCancel = true,
}) then ... end

RLX.ShowTextUI(source, "[E] Open")   -- on the client: RLX.ShowTextUI("[E] Open")

-- Skill check (lockpick, crafting, hacking): one entry per round; the key changes at random among keys.
if RLX.SkillCheck(source, { difficulty = { "easy", "medium", "hard" }, keys = { "E", "Q" } }) then ... end

-- Radial menu around the screen center (mouse), with submenus and icons.
local choice = RLX.OpenRadial(source, { title = "Actions", items = {
  { label = "Hands up", value = "handsup", icon = "hand" },
  { label = "Vehicle", icon = "car", items = { { label = "Lock", value = "lock", icon = "key" } } },
} })

-- Notification with a title and an icon (info, check, alert, x, police, ems, money, car, phone, user, star, hand, box, key, map, gear).
RLX.Notify(source, { title = "Bank", text = "Transfer received: 500 $", kind = "success", icon = "money", duration = 6000 })

-- A timer at the top of the screen (-1: everyone), and GTA's big message.
RLX.ShowTimer(source, { id = "heist", label = "Vault", seconds = 90 })   RLX.HideTimer(source, "heist")
RLX.ShowBigMessage(-1, { title = "HEIST", text = "Fleeca Bank, Route 68", duration = 5000 })
RLX.HideTextUI(source)
```

On-screen help (`ShowTextUI`, interaction points) uses **GTA's own help box** by default (`Config.TextUI = "game"`): the `[E]` of a point becomes the game's key icon, from the player's keyboard. `Config.TextUI = "ui"` uses the `rlx_ui` page instead.

---

## Interaction points and blips

```lua
-- Server: for every player. The server checks distance and job again.
RLX.AddPoint({
  id = "garage_pillbox", coords = { x = 215.8, y = -809.1, z = 30.7 }, radius = 2.0,
  text = "[E] Garage",                                  -- on-screen help inside the zone
  label3d = "Garage",                                   -- floating text (optional)
  marker = { type = 36, color = { r = 61, g = 139, b = 255, a = 160 }, rotate = true, offsetZ = 0.0 },
  job = "mechanic", onDuty = true, minGrade = 1,        -- optional
  onFoot = true,                                        -- on foot only (checked by the server too)
  events = true,                                        -- also "enter" and "exit"
}, function(source, action)
  if action == "press" then ... end
end)
RLX.RemovePoint("garage_pillbox")

RLX.AddBlip({ id = "garage_pillbox", coords = { x = 215.8, y = -809.1, z = 30.7 }, sprite = 357, color = 3, label = "Garage", job = "mechanic" })
RLX.AddBlip({ id = "red_zone", coords = { x = 200.0, y = -930.0, z = 30.7 }, radius = 150.0, color = 1, alpha = 120, label = "Zone" }) -- circle
RLX.AddBlip({ id = "suspect", entity = netId, sprite = 225, color = 1, players = { 3, 7 } })                             -- follows a vehicle, for 2 players
RLX.SetBlipSprite("garage_pillbox", 50)
RLX.RemoveBlip("garage_pillbox")
```

Server blips are **real server blips** (`lsmp.createBlip`): really deleted, sent to arriving players, as a circle (`radius`) or an area (`width` + `height`, `rotation`), attached to an entity (`entity` = netId), transparent (`alpha`), in a dimension (`dimension`), for a list of players (`players`). `job` (with `onDuty`, `minGrade`) restricts them to a job or a gang: the list of players who see them follows job changes, arrivals and departures.

On the client, the same functions create points for this player only: `RLX.AddPoint(def, function(action) end)`. `key` picks the key (38 = E by default).

Client blips (`RLX.AddBlip` in a client script, for this player only) also take `radius` (a circle), `alpha`, `flash` (`true`, or milliseconds of flashing), `pulse` (a circle that breathes: `true` or milliseconds), `route` (GPS route, `routeColor`), `priority` and `duration` (milliseconds, then it goes away by itself). `rlx_dispatch` uses them for its calls.

**Moving a point in game.** A shop counter in a wall, a cloakroom where your map has none: stand where it should be and type **`/movepoint`** (the points within 60 m, closest first) or `/movepoint <id>`, then *Move it here*, *Go to it* or *Put it back*. The new place is kept across restarts (rlx storage `pointMoves`), applied over the resource's own coords, and the blip with the same id follows. Permission `rlx.command.movepoint`. Resources read the place in force with `RLX.GetPointCoords(id)`; `RLX.MovePoint(id, coords)` (`nil`: back to the resource's place), `RLX.GetPointsInRadius(coords, radius)`; event `rlx:pointMoved` (`id, coords, reset`).

---

## Owned vehicles

Table `rlx_vehicles`: unique plate, owner (`citizenid`), model, full properties, garage, stored or out.

```lua
local plate = RLX.AddVehicle(xPlayer.citizenid, "sultan", { garage = "pillbox", props = { color1 = 12 } })
local list = xPlayer.getVehicles()                      -- or RLX.GetVehiclesByOwner(citizenid)
local netId = RLX.SpawnOwnedVehicle(plate, { x = 215.0, y = -800.0, z = 30.5, heading = 70.0 }, { owner = source, warp = true })
local props = RLX.GetVehicleProperties(source, netId)   -- read by the player's game
RLX.StoreVehicle(plate, props, "pillbox")              -- stored, properties kept
```

| Function | |
| --- | --- |
| `RLX.GetVehicle(plate)` | `{ plate, owner, model, props, garage, stored, netId }` |
| `RLX.SetVehicleProperties(plate, props)` · `SetVehicleGarage(plate, garage, stored)` · `SetVehicleOwner(plate, cid)` · `RemoveVehicle(plate)` | |
| `RLX.SpawnVehicle(model, coords, { owner, warp, props, plate, keep })` | A non-owned vehicle, with properties. |
| `RLX.GetVehiclePlate(netId)` · `RLX.GetSpawnedVehicle(plate)` · `RLX.GeneratePlate()` | |

The properties (colors, pearl, wheels, windows, parts, turbo, xenon, extras, neons, livery, plate, engine and body health, fuel, dirt) are applied by every client as soon as the vehicle appears.

**Persistent vehicles** (`Config.Vehicles.persistent`, on by default): an owned vehicle left out stays where it was left: after its owner leaves, after a crash of the game, after a restart of the server.
- Every `persistSeconds` (20) the server notes its place, heading (from the sync data), instance and lock, and its engine and body health (read by the server itself). Column `location` of `rlx_vehicles`.
- **The full damage** (broken windows and doors, burst tyres, fallen bumpers, tank, and the **dents**, measured on a grid around the model) is reported by the game that **simulates** the vehicle (its driver, or a player near it when parked) whenever it changes: a crash, shots, a repair. The server keeps only the damage from it (never the looks).
- The damage is kept apart from the looks (entity meta `rlx:damage`) and **every game that sees the vehicle puts it back** (harmless when it is already there: a dent is only hit while it is shallower than saved). A player who disconnects does not take the vehicle away: it is the same entity, with its damage, for everyone. After a restart of the server the vehicle is a new entity: the same model, the same place and heading, its looks and damage put back.
  - **Dents**: GTA does not let a script read or write the shape of a body, only how deep it is dented at a point. The game measures 30 points (3 across, 5 along, bottom and top); they are rebuilt by hitting from outside until each point is as deep as saved. Only the points still too shallow are hit (a vehicle seen again, already dented: nothing to do), within about a second, and a vehicle that just appeared stays hidden on that screen meanwhile: nobody sees it being dented. Very close, not identical to the millimetre.
  - **Heading**: the game that simulates the vehicle turns it the way it was parked (entity meta `rlx:restore`, kept 2 minutes, as long as nobody moved it).
- Its entity disappears without being stored (a crash, the game cleaning the area): it comes back at its last place.
- The server starts: every vehicle out comes back where it was (after a hot reload of `rlx`, the entities still there are taken back as they are).
- Destroyed (blown up, wrecked): out of the world, at the impound (`rlx_garage`); its owner is told. `/dv` on an owned vehicle: to the impound too.
- Events `rlx:vehicleRestored` (`plate, netId`), `rlx:vehicleLost` (`plate, why`: `wrecked`, `dv`). `persistent = false`: vehicles left out go back to their garage when the server starts.
- **Your own persistence**: hook `vehicleRestore` (`plate, citizenid, model, place`): return `false` to keep a vehicle from coming back, or change `place`.

---

## Vehicle keys and locks

**Keys are items** (`car_key`, `Config.Vehicles.keyItems`): each copy names its plate ("Car key · 12ABC345"). Whoever holds one may lock the vehicle: it is handed over, stolen, stored in a trunk, like any item. Used from the inventory, it is the remote of its vehicle (`rlx_vehiclekeys`, 25 m). The owner gets one when their vehicle comes out (garage, dealership) and they hold none; a character who already owned vehicles before key items gets one per vehicle, once. With `keyItems = false`: the owner and the keys given, without items. A locked vehicle is locked for everyone: entity meta `rlx:locked`, applied by every player, and the server lock of LS:MP.

```lua
RLX.GiveVehicleKeys(source, plate)                         -- a key (item) in their inventory
RLX.GiveVehicleKeys(source, plate, { temporary = true })   -- no item: a rental, a job vehicle, until the character leaves
RLX.RemoveVehicleKeys(source, plate)                       -- every key of this plate they have
RLX.HasVehicleKeys(source, plate)                          -- or xPlayer.hasVehicleKeys(plate)
RLX.GetVehicleKeys(source)                                 -- { { plate, owned, item, temporary } }
RLX.SetVehicleLocked(netId, true, source)             -- source (optional): who did it
RLX.IsVehicleLocked(netId)
```

The lock is kept by the LS:MP server for the vehicle's whole life (`lsmp.setVehicleLockState`): it stays locked when it streams out and back, or when another player drives it. Hook `lockVehicle` (`source, netId, plate, locked`): return `false` to refuse (an alarm, a broken lock). Events `rlx:vehicleKeysChanged` (`source, plate, has`), `rlx:vehicleLockChanged` (`netId, plate, locked, source`). `rlx_vehiclekeys` adds the L key, the targeting options, the remote, `/givekeys` (hands your key to the closest player) and lockpicking on top of it.

---

## Companies

One account per job with `society = true`, per gang if `Config.Societies.gangs`, and those of your resources.

```lua
RLX.GetSocietyMoney("police")
RLX.AddSocietyMoney("police", 5000, "fine")
RLX.RemoveSocietyMoney("police", 1200, "purchase")   -- false if not enough
RLX.GetSociety("police") · RLX.GetSocieties() · RLX.SetSocietyMoney(name, n, reason)
```

`Config.Paycheck.fromSociety = true`: the paycheck is taken from the job's company account (no money, no paycheck).

---

## Statements and transfers

Every movement of the bank accounts and of the company accounts is written down (table `rlx_transactions`): the amount, the balance after it, the reason and the other party. Nothing to call: `addAccountMoney`, the offline payments and the company functions feed it. `Config.Transactions.accounts` lists the character accounts kept (`{ "bank" }` by default: cash changes with every purchase); `keepDays` (90) deletes older lines when the server starts.

```lua
local lines = RLX.GetTransactions(source, { account = "bank", limit = 20 })   -- or a citizenid
-- { { id, account, amount (+/-), balance, reason, label, other, otherName, time (ms) }, ... } newest first
local older = RLX.GetTransactions(source, { limit = 20, before = lines[#lines].id })   -- the next page
RLX.GetSocietyTransactions("police", { limit = 20 })
xPlayer.getTransactions("bank", 10)
```

**Readable reasons.** A statement shows `label`: "Salary", "Transfer", "Purchase", "Bill"… for the core's reasons. Your resource names its own: `RLX.RegisterMoneyReason("garage", { en = "Garage", fr = "Garage" })` matches the reason `garage` and every `garage:<anything>`.

**Transfers.** `RLX.TransferMoney(from, to, amount, opts)` moves money between two parties: a player (`source`), a citizenid (in game or not) or a company (`"society:police"`). Both statements name the other party. It refunds the sender if the money cannot arrive.

```lua
RLX.TransferMoney(source, "AB12CD34", 500)                                   -- bank to bank
RLX.TransferMoney(source, "society:police", 250, { account = "money" })      -- cash into a company
RLX.TransferMoney("society:police", source, 1000, { toAccount = "bank" })    -- a company pays someone
-- opts: account ("bank"), toAccount (= account), fee (paid by the sender on top), feeTo ("society:bank"), reason ("transfer")
```

-> `true` and what was really moved, `{ amount, fee }` (a [hook](#hooks) can change both), or `false` and the reason. Event `rlx:moneyTransferred` (`from, to, amount, account, fee`). `rlx_bank` (transfers, statement) and `rlx_society` (company statement, deposits) use them.

---

## Account numbers and bank cards

**Account numbers.** Every character and every company has an IBAN, created the first time it is needed (table `rlx_bank_accounts`): `SA42 0001 2345 6789 0123`, the country (`Config.Banking.country`), two check digits, the bank code (`bankCode`), then random digits. The check digits work like a real IBAN: a mistyped number is refused instead of reaching someone else. `RLX.TransferMoney` takes an IBAN as `from` or `to`, so a transfer goes to a number, like in a real bank.

```lua
RLX.GetIban(source)                -- "SA42 0001 2345 6789 0123" (or a citizenid, or "society:police"); xPlayer.getIban()
RLX.GetIbanOwner("sa42 0001 2345 6789 0123")   -- { owner, kind = "character" | "society", name, iban }, or nil and why
RLX.FormatIban("SA42000123456789 0123")        -- the same number, written in groups of 4; nil if not valid
RLX.TransferMoney(source, "SA42 0001 2345 6789 0123", 500)
```

**Bank cards** are items (`bank_card`): each copy carries its account and its holder, and shows them in the inventory. Only its holder can use it. A new card cancels the older ones (a lost or stolen card stops working). A new character gets their first card (`Config.Banking.starterCard`).

```lua
RLX.IssueBankCard(source)          -- a new card in their inventory; the older ones stop working
local iban, why = RLX.GetBankCard(source)   -- the account of the valid card they hold, or nil and why (none, not theirs, cancelled)
```

Event `rlx:bankCardIssued` (`source, iban`). `rlx_bank` asks for the card at every ATM (`BankConfig.atmNeedsCard`), sells new cards at the counter (`cardPrice`), and transfers by IBAN with the name of the beneficiary shown before sending.

---

## Shops

A shop is defined once on the server: what the player sees and pays always comes from there, never from their game.

```lua
RLX.RegisterShop("market", {
  label = "24/7",
  mode = "buy",                                -- "buy": players buy; "sell": the shop buys from them (a pawn shop)
  items = {
    { name = "bread", price = 5 },
    { name = "water", price = 3, stock = 50 },  -- stock (optional): counted down, starts again at each restart
    { name = "lockpick", price = 75, job = "mechanic" },
    { weapon = "pistol", label = "Pistol", price = 2500, ammo = 24, license = "weapon" },   -- addWeapon, one at a time
    { ammoFor = "pistol", label = "Ammo (x24)", price = 120, count = 24 },                 -- rounds for a weapon they have
  },
  accounts = { "money", "bank" },              -- how they pay (in "sell" mode: the first one is paid)
  society = "market",                          -- optional: the money goes to (or, selling, comes from) this company
  job = "police", license = "weapon",          -- optional, for the whole shop (job: a name or { police = 2 })
  coords = { x = 25.7, y = -1345.6, z = 29.5 }, radius = 3.0,   -- optional: must stand there
  maxPerPurchase = 50,
})
RLX.OpenShop(source, "market")                 -- the list, the quantity, the payment (waits for the player)
RLX.BuyFromShop(source, "market", "bread", 2, "money")   -- your own window: -> true, total | false, reason
RLX.SellToShop(source, "pawnshop", "phone", 1)
RLX.GetShop(id) · RLX.GetShops(resource) · RLX.RemoveShop(id)
```

A `weapon` entry is named `"weapon:<name>"` and an `ammoFor` entry `"ammo:<name>"` for `BuyFromShop`. Hooks `buyItem` and `sellItem` (`source, shop, item, count, price, account`) refuse a sale or change `price` and `count` (a discount, a happy hour). Events `rlx:shopBought` and `rlx:shopSold` (`source, shop, item, count, total, account`). A resource's shops go away when it stops. `rlx_shops` is the shops of the map, written with this API.

---

## Homes

A **property** is a door in the world (`entrance`), an **interior** and a price. It has an owner (a citizenid), key holders and a lock. Going in puts the player in the property's **own instance**: two owners of the same interior never meet. A player who leaves the game at home comes back inside; at home they leave no [sleeper](#characters-asleep).

```lua
local id = RLX.AddProperty({ id = "vinewood_12", label = "12 Vinewood Hills", interior = "medium", price = 85000,
  entrance = { x = -174.3, y = 502.1, z = 137.4, heading = 190.0 } })   -- kept in rlx_properties; called again: updated
RLX.BuyProperty(source, id)                      -- pays (Config.Properties.account), becomes the owner
RLX.SellProperty(source, id)                     -- sold back for Config.Properties.sellPercent of the price
RLX.SetPropertyOwner(id, citizenid)              -- nil: for sale again (keys taken back, locked)
RLX.GivePropertyKey(id, source) · RLX.RemovePropertyKey(id, source) · RLX.HasPropertyAccess(source, id)
RLX.ChangePropertyLocks(id)                      -- every key made before opens nothing; the owner (in game) gets the new key (no room for it: false, the locks stay)
RLX.SetPropertyLocked(id, false)                 -- unlocked: anyone may come in
RLX.EnterProperty(source, id)                    -- refused if locked without a key; { force = true }: a visitor let in, a police search
RLX.ExitProperty(source)                         -- back at the door
RLX.GetPlayerProperty(source)                    -- the id of the home they are in, or nil
RLX.GetProperty(id)                              -- { id, label, owner, price, interior, interiorLabel, entrance, keys, locked, data, forSale, inside }
RLX.GetProperties({ owner = cid, forSale = true }) · RLX.GetPropertiesByOwner(cid) · RLX.RemoveProperty(id)
RLX.SetPropertyData(id, "garage", { ... })       -- your own data, kept with the property (in `data`)
```

- **Interiors**: `Config.Properties.interiors` (`motel`, `low`, `medium`, `trailer`, `house`): a `spawn` (where you stand after the door, also the way out) and, optionally, `stash` and `wardrobe` points. Add yours (an MLO of your map): `RLX.AddPropertyInterior("loft", { label = "Loft", spawn = { x, y, z, heading }, stash = { x, y, z } })`. `RLX.GetPropertyInteriors()` lists them.
- **Keys are items** (`house_key`, `Config.Properties.keyItems`): each copy names its home. The buyer gets one; `RLX.GivePropertyKey(id, source)` makes another (a copy, for a player in game); whoever holds a valid key opens the door. Changing the locks (`RLX.ChangePropertyLocks`, and on every change of owner) makes all older keys useless. `HasPropertyAccess` with a citizenid alone (a player not in game) answers for the owner only. With `keyItems = false`: a list of key holders by citizenid (`maxKeys`).
- **Storage**: `"property:<id>"` ([stashes](#stashes)), for the owner and key holders, inside. `Config.Properties.raidJobs` (`{ police = 2 }`) may open it too, on duty.
- **Limits and prices**: `maxOwned` (3 per character), `keyCopyPrice` and `locksPrice` (used by `rlx_properties`). `society`: a company receives the purchases and pays the sales back.
- Hooks `enterProperty` (`source, property, force`) and `buyProperty` (`source, property, price, account`: change the price). Events: see [Events](#events).
- **Client**: `RLX.GetCurrentProperty()` (`{ id, label, interior, spawn, stash, wardrobe, owner, access }` or `nil`), local events `rlx:propertyEntered` and `rlx:propertyExited`.

`rlx_properties` is the doors (blips for sale and for your homes, buy, visit, ring, force, a locksmith for an owner who lost their keys), the menu at the inside door (leave, storage, wardrobe, copy of the key, new locks, lock, sell) and `/property` for the staff (create a home where you stand, move its door, change its owner, delete it).

---

## Stashes

A stash has an id, a label, a max weight and item stacks, like the inventory. It opens **in the inventory window**, next to the player's (Deposit, Take, double click). The content is saved in `rlx_stashes`.

Three kinds exist by themselves (`Config.Stashes`):

| Id | Who has access |
| --- | --- |
| `society:<job>` | Employees (min grade `Config.Stashes.societies.minGrade`). "Stash" points of `rlx_society` (`StashPoints`) and boss menu. |
| `trunk:<plate>` | Standing behind an owned vehicle: the inventory key (**Tab**) opens its trunk. |
| `glovebox:<plate>` | Sitting inside: the inventory key opens the glovebox. |
| `property:<id>` | Inside a [home](#homes): its owner and key holders (and `Config.Properties.raidJobs` on duty). |

Other vehicles (traffic, `/car`) have temporary ones (`vtrunk:<netId>`, `vglovebox:<netId>`), emptied when the vehicle disappears (`Config.Stashes.trunks.anyVehicle`).

Your own stashes (house, locker, hideout):

```lua
RLX.RegisterStash("house:12", {
  label = "House", maxWeight = 200000,
  owner = citizenid,                        -- or job = "police" / { police = 2 }, gang = ...
  coords = { x = -269.4, y = -955.3, z = 31.2 }, radius = 3.0,   -- optional: must be next to it
})
RLX.OpenStash(source, "house:12")           -- false, reason if refused
RLX.AddStashItem("house:12", "bread", 5) · RLX.RemoveStashItem(id, name, n) · RLX.GetStash(id) · RLX.ClearStash(id)
RLX.GetStashItemCount(id, name) · RLX.CanAccessStash(source, id)
```

On the client: `RLX.OpenStash(id)`, `RLX.GetVehicleStash()` (the vehicle stash in reach), `RLX.GetOpenStash()`. The `openStash` hook allows locks and keys; `temporary = true`: never saved.

### The inventory window (rlx_inventory) and items on the ground

**Tab** (the `inventory` action; F5 in loadout mode): in three columns, in the colors of RLX. The player on the left: a grid of **40 boxes** (`Config.Inventory.slots`), each item in its own box, kept with the character; the count and weight top right, the label at the bottom (a gun: magazine / spare rounds, "12/38", and its condition bar). In the middle: the **quantity** (empty = the whole stack) and **Use, Give, Close**. On the right: the open stash, otherwise **the ground**. The boxes **1 to 5** are the hotbar: keys **1 to 5** use what is in them (a weapon: in hand / away) and show the five boxes for a moment.
- **Drag and drop**: to another box (swapped with what is there; the same item is stacked; with a quantity, into an empty box: split there), from the stash or the ground to a box of the grid (it goes into that box: `RLX.StashTake(slot, count, toPos)`), to the right side (deposit into the stash, or **drop on the ground**), from the stash (take), onto **Use** or **Give**.
- **Hover**: the details (description, magazine, spare rounds, condition, serial number, attachments, weight). **Double-click**: use (with a stash open: deposit, or take). **Right-click**: Use, Give, Split, Drop (Take, Take all in a stash).
- **Pictures**: `image` in the item definition, otherwise `rlx_inventory/web/img/<item>` in `.png`, `.webp`, `.jpg` or `.svg`, looked for in that order (square, 256 × 256 is enough; transparent background for `.png`, `.webp` and `.svg`): drop a file named after the item, nothing else to declare. Without a picture, a **line icon** drawn for RLX, each in its own soft colour: `icon` in the item definition (`RLX.RegisterItem("donut", { label = "Donut", icon = "bread" })`), otherwise one chosen from the item's name or its weapon kind, otherwise a box. Icons: `bread`, `bottle`, `coffee`, `bandage`, `medkit`, `pill`, `phone`, `radio`, `idcard`, `document`, `key`, `lockpick`, `wrench`, `jerrycan`, `cash`, `coin`, `bag`, `car`, `clock`, `shield`, `cuffs`, `pistol`, `knife`, `grenade`, `ammo`, `card`, `box`.
- **A copy that names itself**: `metadata.label` and `metadata.description` replace the item's own for that copy (a key: "Car key · 12ABC345"), and `metadata.info = { { "Holder", "John Doe" }, ... }` lists lines in the details. Without them, the details list the metadata as they are (fields starting with `_` are hidden).
- **Objects of real life are items**: the money carried (`cash`, `dirty_money`: see below), `car_key` ([vehicle keys](#vehicle-keys-and-locks)), `house_key` ([homes](#homes)), `bank_card` ([bank cards](#account-numbers-and-bank-cards)), the [papers](#papers) (`id_card`, `license_card`, `vehicle_papers`, `badge`), `handcuffs` (needed to cuff, `rlx_police`), `armor_vest` (used: full armor), `phone`, `radio` (needed to talk on the radio, `rlx_voice`).
- **Money carried is items**: an account with `item` in `Config.Accounts` (cash: `cash`, dirty money: `dirty_money`) is the banknotes the player holds, 1 item = 1 $, without weight. They are given, dropped, stored and stolen like any item; `xPlayer.getMoney()`, `addMoney`, `removeMoney` and every payment read and change them, and `rlx:moneyChanged` follows them whatever moved them (reason `inventory`). A balance kept in the account (an older RLX, the starting money, an offline payment) becomes banknotes when the character comes in. Remove `item` to keep a plain account.
- **Drop**: the items go into a bag on the ground at the player's feet (a temporary stash `drop:<n>`, merged with a bag within 1.5 m): anyone standing next to it opens the inventory and finds it on the right side (no "[E]" point; `Config.Drops.pickupPoint = true` adds one). Empty: gone; after `Config.Drops.minutes` (15): gone. `RLX.DropItem(source, slot, count)`, `RLX.GetDrops()`, `RLX.GetNearbyDrop(source)` (client: `RLX.GetNearbyDrop()`), hook `dropItem`, event `rlx:itemDropped`.
- Server API behind it: `xPlayer.moveItem(slot, toBox)`, `xPlayer.splitItem(slot, count)`, `xPlayer.slotAtPos(box)`; each stack has `pos` (its box) in `getInventory()`. Client: `RLX.MoveItem`, `RLX.SplitItem`, `RLX.DropItem`.

---

## The life of an item

Every stack of items has a number, `item.uid`, and an origin, `item.origin` (`{ by, at, from }`: the resource that created it, when, and the stack it was split from). A stack keeps its number when it changes hands whole: given, stored, dropped, picked up. The core sees to it: `addItem` and `removeItem` are used as before.

```lua
for _, item in ipairs(xPlayer.getInventory()) do
  if item.name == "weapon_pistol" then
    local where = RLX.FindItem(item.uid)               -- { kind = "character", citizenid, name, source } or { kind = "stash", stash }
    local life = RLX.GetItemHistory(item.uid, 20)      -- { { action, from, to, resource, time } }, latest first
    xPlayer.removeItem("weapon_pistol", 1, item.uid)   -- this very one
  end
end
```

**Copies.** The same number cannot be in two places. When an inventory or a stash comes with an item that is already somewhere else, the copy is refused, written in the console and in the item logs, and `rlx:duplicateItem` says it. `rlx items check` looks for copies in the whole database.

**History.** `Config.ItemIdentity.history`: `"unique"` (default) follows the unique items (weapons, phones, papers, keys), `"all"` every item, `false` none. Kept `keepDays` days.

---

## Job menu (F6)

**F6** (or `/jobmenu`) opens the actions of the player's job, on duty. Resources add their own; the core picks the target and checks everything again (job, grade, duty, distance):

```lua
RLX.RegisterJobAction({
  id = "cuff", label = "Cuff", description = "The closest person.",
  job = "police",            -- or { "police", "sheriff" }, or { police = 2 } (minimum grade)
  target = "player",         -- "player", "vehicle" or nil
  distance = 2.0, onDuty = true, order = 10,
  key = "K",                 -- optional: a default key (false: no key for this action)
}, function(source, target)
  -- target: the aimed player (source) or the vehicle (netId)
end)
```

Each action is also a key in the game settings, for its job only, without a default key unless `key` gives one ([keys](#player-keys-and-settings)).

Provided: **Bill** (`rlx_billing`, every company job), **Calls** (`rlx_dispatch`), the police actions (`rlx_police`), the EMS actions (`rlx_ambulance`), repair (mechanic) and impound (police, mechanic) in `rlx_basics/server/jobs.lua`, to turn off if your resource does better. `RLX.GetJobActions(source)` gives a player's list.

---

## Statuses, licenses, weapons

- **Statuses** (`Config.Status`): every interval, `decay` is removed; an empty status (or full, if it is `inverse` like stress) costs `damage` health points. `/feed`, `/setstatus`.
- **Licenses** (`Config.Licenses`): `xPlayer.addLicense("driver")`, `hasLicense`… `/givelicense`, `/removelicense`.
- **Weapons**: see below. `/giveweapon`, `/clearweapons`.

### Papers

Papers are items (`documents` module, `Config.Documents`). Each copy carries its holder and what it proves, and shows them in the inventory:
- **ID card** (`id_card`): every character has theirs (a blank ID card, from the starting items or an older RLX, becomes the card of the player who receives it).
- **License cards** (`license_card`, "Driving license · John Doe"): given with each license (`addLicense`), taken back from the holder when it is revoked (`removeLicense`). A copy kept elsewhere then says "Revoked".
- **Registration papers** (`vehicle_papers`): with each vehicle bought for a player in game (`RLX.AddVehicle`), naming its plate, model and owner.
- Characters made before get theirs once, at their next connection.

Shown by someone else (stolen, lent), a paper still shows its holder. `rlx_basics` shows them (use the item: to you and to the closest person) and runs the **city hall** (new papers for a fee: `BasicsConfig.cityHall`).

```lua
RLX.IssueIdCard(source) · RLX.IssueLicenseCard(source, "driver") · RLX.IssueVehiclePapers(source, plate)
local card = RLX.GetDocumentCard(item.metadata)   -- the card to show with RLX.ShowCard (holder, photo, fields, valid or revoked)
```

The checks themselves (a shop asking for `weapon`, a police check) read the official record (`xPlayer.hasLicense`): the card is what players show each other.
### Weapons as items

`Config.Weapons.mode = "items"` (default): everything is an item.
- **A gun** is a unique item (`weapon_pistol`...) with its own metadata: `{ serial = "KXR482913", ammo = 12, durability = 87.5, components = { "COMPONENT_AT_PI_SUPP_02" }, tint = 0 }`. `ammo` is what its **magazine** holds (`clip` per weapon in `shared/weapons.lua`).
- **Spare rounds are items** (`ammo_pistol`, `ammo_smg`, `ammo_rifle`, `ammo_mg`, `ammo_shotgun`, `ammo_sniper`...): **1 item = 1 round**, sold, given, stored and found like anything else. **R** (or using the ammo item) reloads the gun in hand from them; an empty magazine reloads on the trigger.
- **Throwables** (molotov, grenade, smoke, tear gas, flare...) are stackable items: **1 item = 1 throw**; in hand, the count follows the inventory.
- **Melee and tools** (knife, bat, taser, extinguisher, petrol can): no count.
- **In hand**: using the weapon (inventory, or keys **1 to 5**) takes it in hand; using it again puts it away, and only that: an empty magazine does not put it away (GTA's automatic swap and reload are off), the trigger reloads it. The character only ever holds that weapon: the game's weapon wheel and weapon switching are off (on foot and in vehicles), a weapon from elsewhere is removed. `Config.Weapons.equipInVehicle`: `"passengers"` (default: the driver takes it in hand before getting in), `"always"`, `"never"`.
- **Durability** (`Config.Weapons.durability`, `true` by default; `false`: never): each shot wears the gun (`wear` per weapon); at 0 it cannot be taken in hand. `xPlayer.repairWeapon(slot)`.
- **Serial numbers and the registry**: a realistic serial (`Config.Weapons.serialFormat`, `"LLLNNNNNN"`), and **no name on the weapon**: who owns it is in the **weapon registry** (table `rlx_weapon_registry`), for the police: `RLX.GetWeaponRegistration(serial)` → `{ serial, item, citizenid, name, registered }`. New guns are registered under their owner (`Config.Weapons.registry`; `addWeapon(name, ammo, { register = false })`: an unregistered gun, black market). `RLX.RegisterWeaponSerial(serial, citizenid, item)`, `RLX.UnregisterWeaponSerial(serial)`.
- **The loadout methods still work** on top of the items: `xPlayer.addWeapon("pistol", 24)` (the magazine filled, the rest as ammo items; returns `true, serial`), `hasWeapon`, `getWeaponAmmo` (the magazine), `setWeaponAmmo`, `addWeaponAmmo` (ammo items), `removeWeapon`, `removeAllWeapons`, `getLoadout`: every resource written for the loadout works unchanged.
- `xPlayer.getWeapons()` (`{ name, item, slot, kind, serial, ammo, clip, durability, components, tint, equipped }`), `getEquippedWeapon()`, `equipWeapon(slot)`, `unequipWeapon()`, `setWeaponDurability(slot, v)`, `repairWeapon(slot)`, `addWeaponComponent(slot, "COMPONENT_...")`, `removeWeaponComponent`, `setWeaponTint(slot, n)`. `RLX.RegisterWeapon("weapon_x", { label, weight, kind = "gun", ammo = "ammo_pistol", clip = 12, wear = 0.1 })`; a weapon given by name that the list does not know is added as a tool (no count) with a warning. `RLX.GetWeaponList()`.
- Hook `equipWeapon` (`source, item, serial, slot`: cancel). Events `rlx:weaponEquipped` (`source, item, serial`), `rlx:weaponUnequipped`, `rlx:weaponBroken`.
- **For a HUD** (client): `RLX.GetWeaponState()` and the local event `rlx:weaponState`: `{ weapon, label, kind, ammo, clip, spare }` (`spare`: the gun's ammo items in the inventory) or `false`. GTA's own counter shows "12 / 38" (magazine / spare rounds): the game gets the ammo items as the gun's reserve, reloads by itself (R, or the trigger on an empty magazine), and what is left in the gun is reported: the rounds used come out of the ammo items. `HudConfig.ammo = true`: `rlx_hud` shows its own counter instead. In the inventory, a gun's stack has `ammoType` (its ammo item).
- **Messages**: RLX does not narrate what the player sees (weapon put away, no rounds left, item dropped, seatbelt, range...): only refusals and what cannot be seen. A resource adds its own with `RLX.Notify`.
- Switching from `"loadout"` to `"items"`: the weapons characters already had become items at their next connection (magazine filled, the rest as ammo items).

`Config.Weapons.mode = "loadout"`: a list of weapons beside the inventory (saved, given back on spawn, ammo reported).

### GTA's own world

`Config.World`: what the game does by itself, switched on or off in one place. By default, for roleplay:
- `wantedLevel = false`: no wanted stars (nor the chase that comes with them).
- `dispatch = { police, ambulance, fire, army, gangs }`, all `false`: the game sends none of its own services (police cars, helicopters, roadblocks, ambulances, fire trucks, army, gang backup).
- `randomCops = false` (no police patrolling), `distantSirens = false`.
- `npcDropWeapons = false`, `npcDropMoney = false`: NPCs killed or robbed drop neither weapons nor cash. `vehicleRewards = false`: no weapons found in police cars.
- `aggressiveNpcs = true` (GTA): gangs, guards and the army attack on sight; `false`: they leave players alone unless attacked.
- `healthRegen` (`nil`: the game's; `0`: none), `idleCamera = false`.
- `enabled = false`: RLX does not touch GTA's world. Pedestrians and traffic are LS:MP's (`server.cfg`: `Population`, `PopulationPedDensity`, `PopulationVehicleDensity`...).

### Characters asleep

`Config.Sleepers` (on by default): when a player disconnects, their character stays in the world where they left it, **asleep** (an animation of `Config.Sleepers.anim`), dressed as they were, with "Zzz" above them, until they come back: then it wakes up, and they play from that very place. Kept across restarts of the server (`hours`: removed after 72 h; 0: never). `onLogout`: also when going back to the character screen. `invincible` by default.

**Your own persistence**: `Config.Modules.sleepers = false`, or the hook `sleeper` (`source, citizenid, coords`): return `false` for no sleeper, or change `coords`.

It is an RLX NPC (id `sleeper:<citizenid>`, `data.sleeper = citizenid`). To act on sleepers (search a sleeping player, carry them...): an option on the RLX NPCs, `RLX.AddTarget({ id = "search_sleeper", type = "ped", meta = { key = "rlx:ped" }, label = "Search" }, fn)`, whose function checks that `RLX.GetPedFromEntity(info.netId)` starts with `sleeper:`. `RLX.GetSleepers()`, `RLX.GetSleeper(citizenid)`, `RLX.RemoveSleeper(citizenid)`; events `rlx:sleeperAdded`, `rlx:sleeperRemoved` (`citizenid, why`). The appearance is applied by the skin resource (local event `rlx:applySkinTo` with a ped handle, a skin and a sex: part of the `skin` contract).

---

## Offline characters

For boss menus, administration, mail, deliveries, auctions... In game, these functions go through the `xPlayer`; otherwise they write to the database, and the character cannot be loaded during the write.

| Function | |
| --- | --- |
| `RLX.GetEmployees(job)` · `RLX.GetGangMembers(gang)` | `{ charId, citizenid, name, grade, online, lastPlayed }` |
| `RLX.GetCharacter(citizenid)` | `{ charId, citizenid, lsmpId, firstname, lastname, online }` |
| `RLX.SetJobOffline(cid, job, grade)` · `RLX.SetGangOffline(…)` | |
| `RLX.AddAccountMoneyOffline(cid, account, amount, reason)` | Negative amount: withdrawal (refused if not enough). |
| `RLX.GetInventoryOffline(cid)` | The same list as `xPlayer.getInventory()`. `nil` and the reason if the character does not exist. |
| `RLX.AddItemOffline(cid, item, count, metadata)` | Same rules as in game: weight, room, unique items. |
| `RLX.RemoveItemOffline(cid, item, count, which)` | `which`: a stack number, metadata, or an item number (`item.uid`). Refused if they do not have enough. |

```lua
-- A parcel for someone who may be asleep.
local ok, why = RLX.Transaction(function(tx)
  tx.removeAccountMoney(source, "bank", 50, "parcel")
  tx.moveItem(source, citizenid, "phone", 1, item.uid)
end)
```

- The weight limit is `Config.Inventory.maxWeight`: a bonus given in game (`xPlayer.setMaxWeight`) does not count here.
- A weapon or an ID card given without metadata gets its serial number or its name when the character comes back.
- Cash: a withdrawal also takes the banknotes in their pockets. Cash received becomes banknotes when they come back, and is never refused for its weight.
- Hooks `addItemOffline` and `removeItemOffline`, event `rlx:offlineItemsChanged`. When the character is in game, the ordinary ones run instead (`addItem`, `rlx:itemAdded`...).

---

## Logs (files and Discord)

- One file per day in the `rlx` data folder (`Config.Logs.file`).
- Discord: one webhook per category in `server/config.lua` (`webhooks.default`, `joins`, `money`, `items`, `admin`, `deaths`, `reports`, or any category of yours). Messages are grouped (10 per send, every 2 s).
- Automatic: characters loaded, left, created, deleted, money movements above `Config.Logs.moneyThreshold`, item gifts, deaths, **every restricted command**.

```lua
RLX.Log("garage", "Vehicle seized", "12ABC345 by officer Smith", "warning", { { name = "Garage", value = "Impound" } })
```

---

## Reports and tickets

A player calls the staff with `/report <message>`. A resource can open a ticket by itself: an anticheat that saw something, a refund request, a "report a bug" button in your phone. The staff claims the ticket, answers, closes it with a note. The player is told at each step, in the chat and on screen; one who left reads the answers they missed when they come back. Tickets are kept in the database (table `rlx_reports`) and survive a restart. `rlx_admin` shows them in its **Reports** tab; your own resource can show them its way (a Discord bot, a phone app, a tablet for the staff) with the same functions.

```lua
-- A resource opens a ticket about a player (no author: source nil)
RLX.CreateReport(nil, { message = "Speed: 410 km/h on foot", category = "anticheat", target = source, name = "Anticheat", data = { speed = 410 } })

-- Your own categories, seen only by the staff that has the permission
RLX.RegisterReportCategory("refund", { label = { en = "Refund", fr = "Remboursement" }, permission = "myserver.refunds" })

-- Sort them: everything about money goes to "refund"
RLX.AddHook("createReport", function(d)
  if d.message:lower():find("money") then d.category = "refund"; return d end
end)

-- Send them where you want
lsmp.on("rlx:reportCreated", function(report) print("ticket #" .. report.id .. ": " .. report.message) end)
```

| Function | |
| --- | --- |
| `RLX.CreateReport(source, opts)` | Opens a ticket. `source`: the player who writes it, or `nil` for your resource. `opts`: `message` (required), `category` (`"general"` by default), `target` (a source or a citizenid: the player it is about), `data` (your own table, kept), `name` (the author shown when `source` is nil). Returns its id. A player waits `Config.Reports.cooldown` seconds between two tickets and has `maxOpen` open at most. Waits for the database. |
| `RLX.GetReport(id)` | The ticket: `{ id, category, categoryLabel, status, message, author, target, coords, staff, messages, data, note, created, updated, closed }`. `status`: `"open"`, `"claimed"` or `"closed"`. `author` and `target`: `{ name, citizenid, source }` (`source` when they are online). `messages`: `{ from = "player" or "staff", name, text, at }`. |
| `RLX.GetReports(filter)` | The tickets, newest first. `filter`: `status` (`"active"`: open and claimed, by default; `"open"`, `"claimed"`, `"closed"`), `category`, `source` (only what this staff member may handle), `limit` (100). Closed tickets are read from the database (waits). |
| `RLX.GetPlayerReports(source, limit)` | The tickets a player wrote, open and closed, newest first (10). Waits. |
| `RLX.ClaimReport(id, staff)` | A staff member takes it (`staff`: their source, or `nil` for your resource). The author is told. |
| `RLX.ReplyReport(id, source, text)` | A message in the ticket, from its author, a staff member or your resource (`nil`). The other side is told. A staff member who answers an open ticket takes it. |
| `RLX.CloseReport(id, source, note)` | Closes it; `note` goes to the author. Its author can close it too. |
| `RLX.RegisterReportCategory(name, def)` | `def`: `label` (text or `{ en, fr }`), `permission` (the staff who see it; `Config.Reports.permission` otherwise). `nil` removes it. |

Players: `/report <message>` opens a ticket, `/report` alone lists theirs, `/reportreply <message>` answers in their last open ticket.

`Config.Reports`: `permission` (`rlx.admin.reports`: the staff that sees tickets), `cooldown` (60 s), `maxOpen` (3), `maxLength` (500), `keepDays` (30: closed tickets older than that are deleted at start), `command` (`false`: no `/report`, for your own commands), `categories`. Each new ticket goes to the `reports` log (and its Discord webhook).

Error codes: `report_empty`, `report_wait`, `report_too_many`, `report_category`, `report_gone` (closed or unknown), `report_denied` (not staff for this category), `report_bad_player`.

---

## Commands

```lua
RLX.RegisterCommand("pay", {
  help = "Give cash",
  permission = false,                 -- false: everyone; "my.right"; nil: "command.pay"
  console = false,
  params = {
    { name = "player", type = "player" },
    { name = "amount", type = "int" },
    { name = "reason", type = "text", optional = true },
  },
}, function(ctx, args)
  -- ctx = { source, player (xPlayer), raw, reply(text, kind) }
  ctx.reply("Paid " .. args.amount .. " $", "success")
end)
```

Types: `player` (id or `me`, loaded character), `playerId`, `number`, `int`, `string`, `text` (rest of the line), `item`, `job`, `gang`, `account`. The handler runs in a thread. Players type commands in the chat (`/pay 3 100`) or the F8 console (`pay 3 100`). In usage messages, parameter names are translated with the `param_<name>` keys of `rlx/locales/<lang>.lua`, and a built-in command without `help` uses the `help_<name>` key.

### Client-side commands

A command that needs nothing from the server (open a menu, a window) is created **on the client**, with the same function. It works in the chat (`/phone`) **and** in the F8 console (`phone`):

```lua
-- client
RLX.RegisterCommand("phone", { help = "Take out your phone" }, function(args, raw)
  OpenPhone()
end)
```

The chat first runs the client command if it exists, otherwise it sends the line to the server. Another chat than `rlx_chat` does the same with `RLX.RunCommand(line)` (returns `false` if it is not a client command). The chat suggestions list both (`RLX.GetCommands()`).

LS:MP's developer commands (`/reload`, `/lua`, `/slua`, `/profiler`…) live in the F8 console only: no script can run them. Typed in the chat, RLX says so instead of "unknown command". In F8, `/lua` runs on **your client** and `/slua` on the **server**: server functions (`RLX.GetPlayerCoords`, `RLX.CreateInstance`, `RLX.AddDecal`…) are tested with `/slua @your_resource ...`.

`/help [search]` (also `/commands`) opens the list of the commands **this player** may run (server and client, with their usage and description); a command with a permission is only listed for those who hold it. The permission given to `RLX.RegisterCommand` is used for that.

### Built-in commands (permission `rlx.command.<name>`)

| Players, money, items | `/setjob`, `/setgang`, `/setjoboffline <citizenid> <job> [grade]`, `/givemoney`, `/giveaccountmoney`, `/setaccountmoney`, `/giveitem`, `/removeitem`, `/clearinventory` |
| --- | --- |
| Weapons, licenses, statuses | `/giveweapon <player> <weapon> [ammo]`, `/clearweapons`, `/givelicense`, `/removelicense`, `/feed [player]`, `/setstatus <player> <status> <value>` |
| Health | `/revive [player]`, `/heal [player]`, `/kill [player]` |
| Movement | `/tp <x> <y> <z>`, `/tpm`, `/goto`, `/bring`, `/coords`, `/freeze <player>` |
| Vehicles | `/car <model>`, `/dv [radius]` (no radius: the vehicle you are in or the closest one; with one: every empty vehicle around; a deleted owned vehicle is recovered at the impound), `/fix`, `/givecar <player> <model>` |
| Points | `/movepoint [id]`: move an interaction point (and its blip) to where you stand, go to it, or put it back (kept) |
| Server | `/noclip` (its own camera, glued to you: no lag when you turn back), `/weather <type|auto> [minutes]`, `/season <winter|spring|summer|autumn|none|auto> [seconds]`, `/snow <on|off|depth|clear> [seconds|cm]`, `/snowlayer [on|off]` (every player, for their own screen, when `Config.Seasons.playerChoice` allows it), `/time <hour|freeze|play|speed|auto> [minutes|ms]` (game time for everyone, LS:MP 0.6.9: kept across restarts; `speed 60000` = real time), `/announce <text>`, `/society <company> [amount]`, `/setmaxchars <player> <n>`, `/kick`, `/save`, `/rlxplayers` |
| Everyone | `/help [search]` (`/commands`), `/logout`, `/duty`, `/job`, `/photo`, `/jobmenu` |

`me` means yourself: `/giveitem me bread 5`.

---

## Database

Your resources can use RLX's database, **even in the sandbox**:

```lua
lsmp.createThread(function()
  RLX.DB.query("CREATE TABLE IF NOT EXISTS my_garage (id INT AUTO_INCREMENT PRIMARY KEY, citizenid VARCHAR(16), note TEXT)")
  local id = RLX.DB.insert("INSERT INTO my_garage (citizenid, note) VALUES (?, ?)", { xPlayer.citizenid, "..." })
  local rows = RLX.DB.query("SELECT * FROM my_garage WHERE citizenid = ?", { xPlayer.citizenid })
  local count = RLX.DB.scalar("SELECT COUNT(*) FROM my_garage")
end)
```

A query that takes more than 60 seconds fails instead of waiting forever (a database server that is stuck accepts the connection, then never answers), and the console says so when the database has not answered 15 seconds after the start. Both limits are in `rlx/server/config.lua`: `queryTimeoutMs` (60000) and `connectTimeoutMs` (10000).

`RLX.DB.query` (rows or `{ affectedRows, insertId }`), `single` (first row), `scalar` (first value), `insert` (`insertId`), `update` (`affectedRows`). Always `?`. `NULL` arrives as `lsmp.null`.

### How RLX saves

What changes together is saved together: every inventory, account, stash, company and home that changed is written in **one** database transaction. An item given is never saved with its new owner while the old one still has it.

1. **The journal**, a file in the data folder of `rlx`: within a quarter of a second (`Config.Save.journalMs`), and right after a `RLX.Transaction`.
2. **The database**, every two seconds (`Config.Save.databaseSeconds`). The journal is then emptied.

The server crashes in between: the journal is read again at the next start, before anybody can play, and the console says what was recovered. The database goes down: players keep playing, the changes wait in the journal and are written when it comes back. A backup of the database is put back: the journal, which does not belong to it, is set aside instead of being written over it.

What can still be lost is what happened in the last quarter of a second before a crash, always as a whole. The spawn of a vehicle or the content of a traffic vehicle's trunk is not saved.

RLX tables: `rlx_state` (saves, bags on the ground), `rlx_item_history` (life of the items), `rlx_users` (accounts, `max_chars`, `data` = player settings), `rlx_characters` (characters; `accounts`, `inventory`, `metadata`, `skin`, `position` as JSON; soft delete), `rlx_vehicles`, `rlx_societies`, `rlx_stashes`, `rlx_photos`, `rlx_weapon_registry`, `rlx_transactions` (statements), `rlx_bank_accounts` (account numbers, cards), `rlx_properties` (homes), `rlx_reports` (tickets).

---

## Client API and game tools

In a client script that has `lib/rlx.lua`:

| Function | |
| --- | --- |
| `RLX.GetPlayerData()` · `RLX.IsPlayerLoaded()` · `RLX.IsDead()` | |
| `RLX.GetJob()` · `RLX.GetGang()` · `RLX.GetMeta(key)` · `RLX.GetStatus(name)` · `RLX.HasLicense(name)` · `RLX.GetLoadout()` | |
| `RLX.GetAccountMoney(name)` · `RLX.GetItemCount(name)` · `RLX.HasItem(name, n)` | |
| `RLX.GetShared()` · `RLX.GetItems()` · `RLX.GetJobs()` · `RLX.IsModuleEnabled(name)` · `RLX.GetLocale()` | |
| `RLX.ShowNotification(text, kind, ms)` | |
| `RLX.OpenMenu`, `RLX.Input`, `RLX.Confirm`, `RLX.ProgressBar`, `RLX.CancelProgressBar`, `RLX.ShowTextUI`, `RLX.HideTextUI` | [Interface](#interface-menus-inputs-progress) |
| `RLX.OpenDialog`, `RLX.PlayCamera`, `RLX.StopCamera`, `RLX.ShowCountdown` | [Dialogs, camera paths](#dialogs-with-a-character-camera-paths) |
| `RLX.SetCinemaMode(on)` · `RLX.IsCinemaMode()` | Hides GTA's HUD and every RLX page (HUD, chat, notifications) while a film plays. |
| `RLX.KeepPage(page, url, { cinema })` | Keeps a page of your resource up: when its process crashes again and again, LS:MP leaves it down, and RLX loads it again (its `load` handler sends its state again). It also hides during the cinema mode (`cinema = false`: never). Returns the page: `local page = RLX.KeepPage(lsmp.createBrowser(url, opts), url)`. |
| `RLX.AddPoint(def, fn)`, `RLX.RemovePoint(id)`, `RLX.AddBlip(def)`, `RLX.RemoveBlip(id)` | For this player. |
| `RLX.GetClosestPlayer(maxDistance)` · `RLX.GetPlayersInRadius(radius)` · `RLX.GetClosestVehicle(maxDistance)` | `playerId, distance` / list / `netId`. |
| `RLX.GetVehicleProperties(netId)` · `RLX.SetVehicleProperties(netId, props)` | |
| `RLX.PlayAnim(dict, clip, { flag, duration })` · `RLX.StopAnim()` · `RLX.RequestModel(model)` | |
| `RLX.OpenInventory()` · `RLX.CloseInventory()` · `RLX.Teleport(x, y, z, heading, findGround)` | |
| `RLX.OnKey(action, onPress, onRelease)` · `RLX.IsKeyDown(action)` · `RLX.GetEffectiveKey(action)` · `RLX.GetKey(action)` · `RLX.GetKeyLabel(action)` · `RLX.RegisterKeyAction(name, label, default, group, { job, permission })` · `RLX.OpenSettings()` · `RLX.GetSetting(key)` · `RLX.SetSetting(key, value)` | [Keys and settings](#player-keys-and-settings). |
| `RLX.GetCurrentVehicle()` · `RLX.IsInVehicle()` | The vehicle you sit in (netId), without the LS:MP trap ("Good to know"). |
| `RLX.RaycastCamera(dist)` · `RLX.GetAimedEntity(dist, opts)` · `RLX.GetEntityCenter(entity, model)` · `RLX.GetEntityModelSafe(entity)` · `RLX.Highlight(entity, opts)` · `RLX.PlaceObject(model, opts)` | [Aim and placement](#props-aim-and-placement). |
| `RLX.GetTargetOptions(info)` · `RLX.RunTarget(key, info)` · `RLX.GetTargetDebug()` · `RLX.ShowCard(card)` · `RLX.TakePhoto()` | Targeting, cards, portrait (`TakePhoto` returns `false, reason`). |
| `RLX.ShowHelp(text, ms)` · `RLX.HideHelp()` · `RLX.ShowSubtitle(text, ms)` | Game texts: the help box top left (`~INPUT_CONTEXT~` tokens become GTA's key icons; `{lock}`: the key the player uses for an RLX action), the subtitle at the bottom. |
| `RLX.Add3DText(id, coords, text, { distance, scale, color })` · `RLX.Remove3DText(id)` | Floating text placed once, drawn by the core (removed when the resource stops). |
| `RLX.ShowKeyHints(list)` · `RLX.HideKeyHints()` | **GTA's** key bar (its "instructional buttons", bottom right, the key icons of the player's keyboard); if the game cannot draw it, the `rlx_ui` page takes over: `{ { keys = { 32, 34, 33, 35 }, label = "Move" }, { keys = { "wheel" }, label = "Speed" } }`. A key = a game control, `"action:lock"` (key chosen in the settings) or a name: `wheel`, `mouse`, `lmb`, `rmb`, `shift`, `ctrl`, `alt`, `space`, `enter`, `esc`, `tab`. |
| `RLX.OpenStash(id)` · `RLX.StashDeposit(slot, n)` · `RLX.StashTake(slot, n, toPos)` · `RLX.CloseStash()` · `RLX.GetOpenStash()` · `RLX.GetVehicleStash()` | [Stashes](#stashes). |
| `RLX.UseItem(slot)` · `RLX.GiveItem(player, slot, n)` · `RLX.GiveMoney(player, amount)` · `RLX.Respawn()` | Player actions (checked by the server). |
| `RLX.OpenSkinMenu(opts)` · `RLX.SaveSkin(appearance)` | Appearance. |
| `RLX.RegisterProvider(kind)` · `RLX.GetProviders()` · `RLX.GetConfig(key)` · `RLX.GetLocale()` | For facade resources. |
| `RLX.TriggerServerCallback(name, cb, ...)` · `RLX.Callback(name, ...)` | |
| `RLX.GetSession()` · `RLX.SelectCharacter(id)` · `RLX.CreateCharacter(data)` · `RLX.DeleteCharacter(id)` | For your character screen. |
| `RLX.Localize(table)` · `RLX.Translator(Locales)` | [Languages](#languages) (server too). |

---

## Player keys and settings

**The keys are changed in the game settings**, like every other game key: **Esc > Settings > Key Bindings**, in the category named after the server (for now LS:MP shows this category to developers only; the defaults work for everyone). Every RLX action is an LS:MP key mapping (`lsmp.keys`), declared once with its default key: LS:MP keeps each player's choice on their machine. So:
- nothing fires while the player types (chat, a focused page, the console), and a held key is released when that starts;
- a controller works;
- any keyboard key, mouse button or combination can be bound (`Ctrl+N`, `Mouse4`).

**Each player sees their own keys.** LS:MP shows one category per server, so RLX puts the group in front of each key ("Vehicle · Seatbelt", "Police · Cuff") and declares them group after group (`Config.KeyGroups`: General, Inventory, Character, Vehicle, Voice, Jobs, then each job, Staff last; `Config.KeyGroupPrefix = false` for the bare labels). A key kept for a job or a permission is **declared only for those players**: a police officer sees the police keys, a paramedic the EMS keys, the staff the staff keys, and the others do not see them at all. It appears and disappears with the job, the grade or the permission; LS:MP keeps the player's binding for when it comes back.
- **Every action of the job menu (F6) is also a key**, in the group of its job, without a default key: the player binds the ones they use. `key = "K"` in `RLX.RegisterJobAction` gives a default, `key = false` none at all. Pressed, it does the action on the closest player or vehicle, checked by the server like the menu.
- Your own keys: `RLX.RegisterKeyAction(name, label, default, group, { job = "police" | { police = 2 } | { "police", "ambulance" }, permission = "my.right" })`.

RLX has no key page or key command of its own any more. A resource can still show the list: `RLX.OpenSettings()` (a menu with this player's keys, the key in effect, `*` when changed by the player, and where to change them) or `RLX.GetKeyActions()`.

LS:MP letters are the letters **printed** on the player's keyboard: a default `Z` is the forward key on AZERTY. RLX defaults avoid Z, Q, W, A and the keys GTA uses; do the same for your own actions.

| Action | Default | | Action | Default |
| --- | --- | --- | --- | --- |
| Inventory | Tab (F5 in loadout mode) | | Seatbelt | B |
| Job menu | F6 | | Lock | L |
| Vehicle menu | F7 | | Voice range | F11 |
| Targeting (hold) | Alt | | Radio (hold) | Caps Lock |
| Player IDs (staff only, hold) | Home | | Hands up | X |
| Fall down / get up | G | | Crouch | Ctrl |
| Inventory slots 1-5 | 1 to 5 | | Accept / refuse a request | Y / N |
| Staff menu (`rlx_admin`, staff only) | F9 | | Call for help, unconscious (`rlx_ambulance`) | H |
| Last call: GPS (`rlx_dispatch`, its jobs only) | J | | The job menu actions (their job only) | to choose |

In your resource (client):

```lua
RLX.RegisterKeyAction("phone", { en = "Phone", fr = "Téléphone" }, "M", "Character")  -- your own action (default M)
RLX.OnKey("phone", function() OpenPhone() end, function() --[[ released ]] end)       -- press / release
if RLX.IsKeyDown("phone") then ... end                                                -- held (read locally, free)
RLX.GetEffectiveKey("phone")   -- the key in effect for this player ("M", "Ctrl+N"...)
```

`RLX.OnKey`: use it rather than reading a control. A default is an id of `Keys.KEYBOARD` (`rlx/shared/keys.lua`) or any LS:MP key name (`"Ctrl+N"`, `"Mouse4"`). `RLX.GetKey(action)` gives the game control under the key in effect, or `nil` (to disable the game's own action on it, like the crouch key does). `Keys.token(control)` gives the `~INPUT_…~` token GTA draws as the key icon in its texts. Players change their keys in the game settings (`RLX.SetKey` answers so).

### Minimap, game HUD, pause menu

- `rlx_hud`: its panel sits **right of the minimap** and follows it (`HudConfig.statusPosition = "minimap"`; `"bottom-right"`, `"top-left"`): the job and gang with their grade (always shown, a green dot on duty), the cash and the bank, and round gauges with an icon for health, armor, each status marked `hud = true`, the voice range and the radio. GTA's own cash and bank are hidden (`HudConfig.hideGameHud`), and so is the recording indicator of the Rockstar Editor (LS:MP keeps the editor itself). `HudConfig.job`, `gang`, `money`, `vitals`, `status`, `voice` turn each part off.
- `rlx_hud`: `HudConfig.minimap = "edge"` puts the minimap in the corner of an ultrawide screen (GTA leaves it in a centered 16:9 band); `"game"` keeps GTA's place; a rectangle `{ x, y, width, height }` puts it where you want. The HUD lines itself up on the real minimap (`lsmp.hud.getMinimapRect`).
- `HudConfig.hideGameHud`: parts of GTA's HUD hidden (by default the vehicle name, the district and the street, which our HUD already shows).
- `Config.PauseMenu` (core): hide or rename the tabs of the pause menu (`map`, `info`, `gallery`, `stats`; SETTINGS always stays): `{ hide = { "stats" }, labels = { info = { en = "Server", fr = "Serveur" } } }`.

**Settings** (any value, kept with the account): `RLX.GetSetting(key)`, `RLX.SetSetting(key, value)` on the client; `RLX.GetPlayerSetting(source, key)`, `RLX.SetPlayerSetting(source, key, value)` on the server; local event `rlx:settingChanged`.

---

## What LS:MP adds

| What | How |
| --- | --- |
| **Character portraits** | The game draws the ped alone in a render scene, off screen: a sharp photo (256 × 256) on the ID card and the character screen. `/photo` to take it again. `Config.Photos`. |
| **Targeting by the image** | The picker finds what is drawn under the eye (map scenery included) and the aimed position (zones). |
| **Built-in voice** | Channels, ranges, radio, calls, on the server. |
| **Shared state** | Global meta and entity meta (IPL, locking, fuel): received by every player, even those arriving later. |
| **Discord presence** | The character's name and job on the player's Discord profile. `Config.Discord`. |
| **Names above heads** | Hidden or reduced (`Config.Nametags`); player IDs while holding **Home**, for staff (`rlx_hud`, permission `rlx.hud.ids`). |
| **Native bans** | `rlx_admin` bans through LS:MP (account and hardware), listed in the LS:MP admin panel. |
| **Checkpoints the client cannot cheat** | `RLX.StartRoute`: the server follows each player's real path between two checks (a checkpoint crossed at full speed counts), the client only draws. |
| **NPCs that keep their orders** | `RLX.AddPed`: the behavior is an LS:MP **AI intent**, kept by the server and applied again by every player who simulates the NPC in turn: a guard keeps guarding when players come and go. |
| **HTTP from a resource** | Any resource can answer HTTP on the server's port (`lsmp.http.serve`, `/res/<resource>/`): a JSON API for your website, a webhook. |
| **Clothes set by the server** | `RLX.SetOutfit`: the server dresses the ped for everyone (uniforms). |
| **Synchronized scenes** | `RLX.PlaySyncScene`: animations of several players aligned and identical everywhere, started by the server (cuffing). |
| **View of a player's game** | `RLX.CapturePlayerView`: an image of their game, rendered in a frame they do not see, without the interface (moderation). `RLX.SpectatePlayer`: follow them live. |
| **Live screens in the world** | `RLX.AddScreen`: any web page of your resource on a wall or a vehicle, for everyone, lit like the world (3D browser + decal). |
| **Hot reload** | Save a file: with `DevReload=auto` it reloads by itself in 20 ms, without restarting or disconnecting anyone. RLX takes back the characters in game ([details](#development-mode-hot-reload)). |
| **Server blips** | Created and deleted by the server, for a job or a list of players, as a circle or on an entity. |
| **Shared clock** | `/time`: time, pause, speed (up to real time), identical for everyone without sending anything. |
| **Own keys** | LS:MP key mappings: the game's own Key Bindings menu, any key or combination, a controller. |
| **Native key icons** | On-screen help and key bars drawn by GTA itself, with the player's keyboard (`Config.TextUI`, `RLX.ShowKeyHints`, `RLX.ShowHelp`). |

On-screen cards: `RLX.ShowCard(source, { title, subtitle, photo, fields = { { label, value } }, duration })` (ID card, badge, license). The ID card (`id_card` item, given at creation) is shown to the closest person. Server: `RLX.GetCharacterPhoto(citizenid)`, `RLX.ApplySkin(source)` (dress again after `xPlayer.setSkin`).

---

# Replace a part

## How to replace a part

RLX is a base: nothing in it is mandatory except the core (`rlx`). Three ways to put your own work instead:

1. **A screen** (character choice, interface, inventory window, HUD, death screen, appearance): remove the resource (`rlx_identity`, `rlx_ui`, `rlx_inventory`, `rlx_hud`, `rlx_death`, `rlx_skin`) and add yours, following its [contract](#facade-resources-and-their-contracts). Until yours is there, the core copes on its own.
2. **A gameplay resource** (police, garage, shops, bank, fuel, voice…): remove it and add yours. They use only the public API, exactly like yours: read them as examples.
3. **A part of the core**: turn its [module](#modules) off, then either let your resource do the job (death: listen to `playerDeath`, call `RLX.Revive`), or plug your logic into the framework with [`RLX.OverridePlayerMethod`](#extending-or-replacing-xplayer) (inventory, bank) and [hooks](#hooks). The other resources keep calling `xPlayer.addItem`, `RLX.OpenStash`… and reach your code.

To change a behavior without replacing anything: [hooks](#hooks) block or modify every important action, [`RLX.AddPlayerMethod`](#extending-or-replacing-xplayer) adds your methods to every `xPlayer`, and [events](#events) tell you everything that happens.

---

## Facade resources and their contracts

Each screen is a resource that announces itself to the core with `RLX.RegisterProvider(kind)` (on the client) and uses only the public API. To make yours: disable RLX's in `resources.json`, then follow the same contract.

| Kind | Resource | Contract | Without it |
| --- | --- | --- | --- |
| `characters` | `rlx_identity` | Listen to `rlx:characterSelection` (session: `chars`, `maxChars`, `canDelete`, `identity`), call `RLX.SelectCharacter(id)`, `RLX.CreateCharacter({ firstname, lastname, dob, sex, height })`, `RLX.DeleteCharacter(id)` (they return `{ ok, data, err }`). `rlx:characterSelected` and `rlx:playerLoaded` say when to close. | The first character is chosen; if there is none, a "New Citizen" is created. |
| `ui` | `rlx_ui` | Answer the local calls `rlx:ui:menu`, `rlx:ui:input`, `rlx:ui:confirm`, `rlx:ui:progress`, `rlx:ui:cancelProgress`, `rlx:ui:settings` (`lsmp.onCall`), listen to `rlx:ui:textui` (text or `nil`), `rlx:ui:keyhints` and `rlx:ui:card` (card: ID card, badge). | Menus and inputs return `nil` (warning in the console); a progress bar waits for its duration and returns `true`. |
| `notify` | `rlx_ui` | Listen to `rlx:notify` (text, kind, ms). | Game notifications (above the minimap). |
| `skin` | `rlx_skin` | Listen to `rlx:applySkin` (appearance, sex) and dress the ped; answer `rlx:skin:open` (opts) with the saved appearance or `nil`; save with `RLX.SaveSkin(appearance)`. | The ped's default look. |
| `inventory` | `rlx_inventory` | Listen to `rlx:inventory:open` / `rlx:inventory:close`, `rlx:inventoryChanged`; act with `RLX.UseItem(slot)`, `RLX.GiveItem(player, slot, n)`, `RLX.GiveMoney(player, amount)`. Stashes: `rlx:inventory:openStash` and `rlx:stashChanged` (the stash), `RLX.StashDeposit`, `RLX.StashTake`, `RLX.CloseStash()` when closing. | No window and no stashes (the player is told; everything else works). |
| `hud` | `rlx_hud` | `rlx:setAccountMoney`, `rlx:setMeta`, `RLX.GetPlayerData()`. | The game HUD. |
| `death` | `rlx_death` | Listen to `rlx:dead` (delay in s; emitted again when the delay changes) and `rlx:alive`, call `RLX.Respawn()` when the player asks. Show the line other resources send with the local event `rlx_death:hint` (text, `nil` to clear). | Automatic respawn at the hospital after the delay. |

`RLX.GetProviders()` (client) tells who provides what.

### Other replacements

| You want… | How |
| --- | --- |
| Your spawn point (apartment, selector) | `spawn` hook. |
| Your inventory (logic) | `Config.Modules.inventory = false`, then `RLX.OverridePlayerMethod("addItem", ...)` and the other inventory methods. |
| Your bank | `RLX.OverridePlayerMethod("addAccountMoney", ...)` or the money hooks. |
| Your ambulance | `Config.Modules.death = false`: listen to `playerDeath`, call `RLX.Revive(source)`. |
| Your chat | Disable `rlx_chat`, send the `/…` lines to the server: `lsmp.emitServer("rlx:cmd", line)`. |
| Your admin commands | `Config.Modules.adminCommands = false`, then `RLX.RegisterCommand`. |
| Your weapons | `Config.Modules.weapons = false`: weapons are then plain items of your inventory, or your own system. |
| Your garages and persistence | `Config.Vehicles.persistent = false` (vehicles go back to their garage), or `Config.Modules.vehicles = false` and your own table. |
| Your crafting, your ground items, your stashes | `Config.Modules.crafting`, `drops`, `stashes` = `false`, then your resource. |
| Your status system (hunger, thirst…) | `Config.Modules.status = false`, then your resource. |
| Your housing | Keep the core's homes and replace `rlx_properties` (doors, menus) with yours; or `Config.Modules.properties = false` and your own system. |
| Your shops or your bank window | The core's shops and statements stay: replace `rlx_shops` or `rlx_bank` and call `RLX.OpenShop`, `RLX.BuyFromShop`, `RLX.GetTransactions` from your own pages. |

Everything else is set in the `shared/config.lua` files of each resource; their texts are in their `locales/` folder.

---

## Extending or replacing xPlayer

What makes RLX an "anything goes" framework: your resources change the player object **for every other resource**.

```lua
-- Your own method: every resource can call it.
RLX.AddPlayerMethod("getPhoneNumber", function(xPlayer)
  return RLX.DB.scalar("SELECT number FROM phones WHERE citizenid = ?", { xPlayer.citizenid })
end)
-- elsewhere: local number = xPlayer.getPhoneNumber()
```

```lua
-- Replace the framework's inventory with yours (Config.Modules.inventory = false):
RLX.OverridePlayerMethod("addItem", function(xPlayer, name, count, metadata)
  return MyInventory.add(xPlayer.citizenid, name, count, metadata)
end)
RLX.OverridePlayerMethod("removeItem", function(xPlayer, name, count) ... end)
RLX.OverridePlayerMethod("getItemCount", function(xPlayer, name) ... end)
-- ... getInventory, getItem, hasItem, canCarryItem, clearInventory
```

A replaced method is replaced **everywhere**: in every resource, and in the framework itself (`/giveitem`, starting items, gifts…). The original is still reachable: `xPlayer.callOriginal("addItem", name, count, md)`. When your resource stops, the originals come back. Internal methods (`save`, `toClient`, ids…) cannot be replaced.

---

## The bundled resources

What each `rlx_…` resource does, and what to keep in mind to replace it.

---

### Police, EMS and emergency calls

Three resources that work together, each one replaceable. Their places (station, hospital, prison) and lists (fines, weapons, vehicles, uniforms) are in their `shared/config.lua`; their texts in `locales/`.

#### rlx_police

**F6** on duty (the core checks job, duty and distance again):

| Action | What it does |
| --- | --- |
| Cuff / uncuff | Both players play the paired arrest animation together (LS:MP synchronized scene, `cuffScene`), then: no weapon, no sprint, no getting into a vehicle. The player state `police:cuffed` is `true` for every resource (`RLX.GetPlayerState(id, "police:cuffed")`). |
| Escort | The cuffed (or unconscious) person is held next to the officer; again: let go. |
| Put in / take out of the vehicle | The back seats of the closest vehicle (server setter). |
| Search | Money, dirty money, weapons and items of the person, to seize. Without cuffs, the person must accept (`searchNeedsConsent`). |
| Fine | A list from the config or another amount: a bill of `rlx_billing` for the company, or taken from the bank without it. |
| Send to jail | Minutes and reason (`jail.minGrade`). The time left is written on the character every 5 s and when they leave (`rlx:playerUnloading`): a prisoner who reconnects goes back with the time they had left. Leaving the prison area brings them back within seconds. The time left is shown at the top of the screen. |
| Check ID · Licenses | The ID card with the portrait; the licenses, to withdraw one. |
| Vehicle info · Unlock | Plate, model, owner; force the lock. |
| Road objects | Cones and barriers placed in game (`RLX.PlaceObject`), kept for everyone (`RLX.AddProp`), taken back the same way. |

Also: cloakroom (duty, uniform set by the server with `RLX.SetOutfit`, civilian clothes), armory (weapons by grade, vest, give back, the company stash), job vehicles (with keys), and **gunshot alerts**: a civilian who shoots alerts the police with an area on the map (`shots`). Staff commands: `/jail <player> <minutes> [reason]`, `/unjail <player>` (`rlx.command.jail`, `rlx.command.unjail`). API: `lsmp.call("rlx_police:isCuffed" | ":jail" | ":unjail" | ":jailTime", source, ...)`; events `rlx_police:cuffed`, `rlx_police:jailed`, `rlx_police:released`.

#### rlx_ambulance

- **Unconscious**: the death screen says **[H] Call for help** (the `distress` action): the paramedics on duty get an alert with the place. While at least one paramedic is on duty, the respawn waits `respawnWithEms` seconds (300) instead of the usual delay (`RLX.SetRespawnDelay`).
- **F6** on duty: revive (CPR, uses a `medikit`, reward `reviveReward`), treat a light injury (`bandage`) or a serious one (`medikit`), diagnose (unconscious for how long, or health in %), put in / take out of a vehicle.
- Cloakroom, pharmacy (free medikits and bandages, up to a maximum), job vehicles, hospital **reception**: anyone pays to be treated when no paramedic is on duty (`checkIn`).
- API: `lsmp.call("rlx_ambulance:onDuty")`; events `rlx_ambulance:revived` (medic, patient), `rlx_ambulance:distress` (source, alert id).

#### rlx_dispatch

- Citizens: `/911 <message>` (police), `/ems <message>` (EMS) — the list is `DispatchConfig.commands`.
- The units on duty get a **card that slides in** on their screen (code, title, message, street, distance, keys), a sound, and on the map a **flashing blip inside a pulsing circle** (an area for approximate alerts like gunshots) for `duration` seconds; a unit coming on duty receives the calls in progress. Colors, card time and blips: `DispatchConfig.card`, `colors`, `blip`. **F6 > Calls**: take the call (GPS, the caller is told, the others see who took it), GPS only, close it. **J** (the `dispatchLast` action): GPS to the last call.
- Any server resource sends alerts: `lsmp.call("rlx_dispatch:send", { job, title, text, coords, caller, code, icon, sprite, color, radius, duration })` (`icon`: `police`, `ems`, `shots`, `alert`) → id; `:list`, `:close`; events `rlx_dispatch:alert`, `:taken`, `:closed`.

---

### Staff menu (rlx_admin)

**F9** (the `admin` action) or `/admin`, for players with the LS:MP permission `rlx.admin`.

| Tab | What is in it |
| --- | --- |
| **Players** | List (id, character, account, job, on duty, unconscious, **AFK**, staff), search by id, name, account or citizen number, filters. The player sheet, in sub-tabs: **Overview** (identity, LS:MP account, job, gang, money, position, ping, **time played** in total and this session, objects held; go to, bring, revive, heal, feed, freeze, release from jail, **watch live** (a spectator camera that follows them), kill), **Inventory** (items to remove, weapons, licenses to give or remove), **Job** (job and gang with their grades), **Give** (item, money given or set, weapon, owned vehicle), **Sanctions** (private message, warning, jail, kick, ban, staff note), **History** (warnings, kicks, jails, bans, notes of the LS:MP account, kept). |
| **Reports** | The tickets of the core ([Reports and tickets](#reports-and-tickets)): `/report` from players and the ones your resources open, with their category, the player they are about and the conversation. Take it, **answer** (the player reads it in the chat), go to, bring, open the sheet, close with a note. A staff member only sees the categories they have the permission for. |
| **Sanctions** | The bans made from the panel, to lift; lift a ban by LS:MP account number. |
| **Me** | **Streamer mode** (account numbers and positions blurred until the mouse is over them), noclip, god mode, names and IDs over heads, **every player on the map**, GPS teleport, heal or revive myself, repair, delete a vehicle, spawn a vehicle, teleport to coordinates, my position (copied as `x, y, z`, `{ x, y, z, heading }` or `vector4`). |
| **Server** | Players online, in game, on duty, unconscious, **AFK**, open reports, uptime; **everyone at once** (revive, heal, feed, kick — the staff stays); **staff online**; announcement, weather, time (freeze, resume), save everyone. |
| **Dev** | **On screen**: live coordinates (with street, zone, interior) and what you aim at (model, netId, position, heading, health, plate, speed, RLX states). **Clear an area** (empty vehicles, NPCs, objects; never players, RLX props and NPCs). **Place an NPC** (model, scenario, still / walks around / guards: `RLX.AddPed`) or an **object** (ghost placement: `RLX.AddProp`), remove the closest. **Effects** and a **big message** for everyone. The server: entities, what RLX holds (props, NPCs, screens, decals, jobs, items), resources and their state, where to find the profiler. |
| **Journal** | The last staff actions (`journalSize`). |

Lists (jobs, items, accounts...) open on click, with a search field for long ones; dangerous buttons ask for a second click.

**Permissions.** An action that an RLX command already does runs that command (`lsmp.executeCommand`): same permission (`rlx.command.revive`, `rlx.command.setjob`...), same log. The others have their own: `rlx.admin.ban`, `rlx.admin.unban`, `rlx.admin.warn`, `rlx.admin.message`, `rlx.admin.god`, `rlx.admin.names` (names, IDs, players on the map), `rlx.admin.reports`, `rlx.admin.screen` (watch live), `rlx.admin.notes`, `rlx.admin.journal`, `rlx.admin.all` (everyone at once), `rlx.admin.dev` (Dev tab). A moderator sees the rest greyed out; the server checks everything again, and everything is logged (`admin` category and the Journal).

---

### Appearance (rlx_skin)

- On the first run of a new character, the editor opens by itself (without a Cancel button).
- Heritage (two parents, resemblance, skin tone), 20 face features, hair (style, color, highlights), facial hair and makeup (13 layers, opacity, color), eyes, 10 clothing pieces and 5 accessories. Camera on the face, the body or the legs; rotate with the buttons or A / D.
- `/skin [player]` (permission `rlx.command.skin`) opens the editor.
- A clothing store: `local skin = RLX.OpenSkinMenu(source, { categories = { "clothes", "props" } })` (server) returns the saved appearance, or `nil` if the player cancelled. Categories: `heritage`, `face`, `hair`, `overlays`, `eyes`, `clothes`, `props`.
- The appearance is kept by the core (`xPlayer.getSkin()`, `xPlayer.setSkin(table)`).

---

### Whitelist (rlx_whitelist)

Drives the LS:MP whitelist (the same as in the admin panel). Permission `rlx.command.whitelist`.

| Command | |
| --- | --- |
| `/whitelist status` · `on` · `off` | State, turn on, turn off. |
| `/whitelist add <LS:MP account number> [note]` | Allow an account. |
| `/whitelist addplayer <id>` | Allow a connected player's account. |
| `/whitelist remove <account number>` | Remove. |
| `/whitelist add name <nickname>` · `add ip <address>` | By nickname or address. |

`WhitelistConfig.enabledOnStart` (in `rlx_whitelist/shared/config.lua`) can force the state at start.

---

### Game resources (rlx_shops, rlx_bank, rlx_garage, rlx_society, rlx_billing, rlx_vehicleshop, rlx_properties)

They run on the server only and use only the public API: interaction points, menus and inputs of `rlx_ui`. Each one is set in its `shared/config.lua` (places, prices; texts in `locales/`) and can be disabled or replaced.

| Resource | What the player does | Settings |
| --- | --- | --- |
| `rlx_shops` | At the counter, E: pick an item, the quantity, pay cash or by card. Every 24/7, LTD, Rob's Liquor, hardware store and Ammu-Nation of the base map is placed, and a pawn shop that buys from players. Built on [`RLX.RegisterShop`](#shops). | `Shops` (places, blips, items, prices, `job`, `license`, `mode = "sell"`, `society`, `stock`), `ShopsConfig.payment`. Also from LSAdmin, applied at once: `Shops.superette.items`, `Shops.<new id>` ([RLX.UseConfig](#settings-of-your-resources-rlxuseconfig)). |
| `rlx_bank` | At the counter: balance and **account number (IBAN)**, deposit, withdrawal, **transfer to an IBAN** (even to an offline player or a company; the beneficiary's name is shown before sending), **statement** (the last movements, with who sent or received), **a new bank card** (the old ones stop working). At **any ATM of the map** (Alt, by model), **with your bank card**: deposit, withdrawal, statement. | `Banks`, `ATMs`, `BankConfig.atmModels`, `atmNeedsCard`, `cardPrice`, `transferFeePercent`, `feeSociety`, `statementLines`. |
| `rlx_garage` | At the terminal: take out a stored vehicle. In the red zone, at the wheel: store it (properties kept). At the impound: recover a lost vehicle for a fee. | `Garages`, `Impounds` (fee, account, company that cashes it), `GarageConfig.anyGarage`. |
| `rlx_society` | Boss office or `/company`: account and its IBAN (deposit, withdrawal, transfer to an IBAN, statement), employees (even offline: promote, demote, fire), hire the closest player (they must accept). | `BossPoints`, `SocietyConfig`. Only `isBoss` grades; a boss promotes nobody to their level. |
| `rlx_billing` | `/bill <player> <amount> [reason]` or F6 → Bill (on duty, the money goes to the company); `/bills` to pay from the bank. A bill is never paid twice. | `BillingConfig` (`allowPersonal`, distance, account). Other resources: `lsmp.call("rlx_billing:send", target, amount, reason, society)`. |
| `rlx_vehicleshop` | At the salesman, E: category, model, payment, confirmation. The vehicle comes out on the parking spot (or waits in the garage if it is taken) and is then handled with `rlx_garage`. | `VehicleShops` (places, spots, garage, categories, company that cashes it), `Catalog`, `VehicleShopConfig` (accounts, license). Hook `vehicleshop:buy` (price, refusal). |
| `rlx_properties` | At a door, E: buy or visit a home for sale; enter, lock or unlock your own; ring (the people inside open); force it (police). Inside, at the door: leave, storage, wardrobe (`rlx_clotheshop`), manage (a copy of the key, new locks, lock, sell back); an owner who lost their keys calls a locksmith at the door. Blips: homes for sale, and your own. Staff: **`/property`** creates a home where you stand (name, interior, price), moves its door, changes its owner, deletes it. | `PropertiesConfig` (blips, command, permission `rlx.properties.admin`, `ringSeconds`, `raidSeconds`), `PropertyList` (homes created at start). Prices, interiors, keys and the share paid back: `Config.Properties` of `rlx`. |

Events emitted: `rlx_shops:bought`, `rlx_bank:transfer`, `rlx_billing:sent`, `rlx_billing:paid`, `rlx_vehicleshop:bought`.

---

### Targeting (rlx_target)

**Holding Alt** (action `target` of the keys) shows an **eye** in the center. On something with options, the eye turns blue and the list shows next to it; **left click**: the cursor appears, click the option (a single option: chosen directly). GTA's key bar shows the left-click icon. Releasing Alt, Escape or right click: closed. Nothing is outlined.

Options are declared by resources, **on the server**, and checked again by the server (job, item, distance, model, zone):

```lua
RLX.AddTarget({
  id = "atm", label = "Use the ATM",
  type = "object",                 -- "vehicle", "ped", "player", "object" or "zone"
  models = { "prop_atm_01", "prop_atm_02", "prop_atm_03", "prop_fleeca_atm" },
  distance = 1.5, job = nil, item = nil, owned = nil, order = 10,
  -- ped = "shopkeeper"                          only this RLX NPC (RLX.AddPed id)
  -- prop = "stall_1"                            only this RLX prop (RLX.AddProp id)
  -- meta = { key = "myres:kind", value = "atm" }  only entities carrying this meta
}, function(source, info)
  -- info = { netId?, player?, model, coords, plate? }
end)

-- A zone: anything aimed at inside it (counter, desk, door, map scenery).
RLX.AddTarget({ id = "reception", label = "Talk to the reception", type = "zone",
  coords = { x = 441.8, y = -982.0, z = 30.7 }, radius = 1.2 }, function(source, info) end)
```

The LS:MP "picker" reads what is **drawn** under the eye: it finds the map scenery (ATMs, pumps), even without collision, and gives the aimed position (hence zones). A scenery object has no netId: `models` is then required. **Optional**: everything targetable also has a key or a point (L for the keys, E in the stations). No targeting from a vehicle (`TargetConfig.inVehicle`). The type (vehicle, ped, object) is asked from the game: the LS:MP picker sometimes reports it wrong (a car as "object", a pump without a type). **`/targetdebug`**: on-screen diagnostics (what the eye sees, and why each option is left out). On the client: `RLX.GetTargetOptions(info)`, `RLX.RunTarget(key, info)` for your own display. Hook `target`.

---

### Voice and radio (rlx_voice)

The LS:MP built-in voice (no Mumble, no separate server): the server decides who hears whom.

- **Proximity**: three ranges (whisper 3 m, normal 12 m, shout 25 m), **Y** to switch: a glowing ribbon on the ground at the exact range, following the ground, with a slow wave running out to it, colored per range (`VoiceConfig.display`), plus a notification. An unconscious player goes silent. When LS:MP refuses the 3D voice (no Patreon), the range is still chosen and kept, the HUD shows it struck through, and the player is told once why.
- **Radio**: `radio` item (use it to choose your frequency) or `/radio <frequency>`, `/radio off`. Frequencies reserved for jobs (`VoiceConfig.radio.restricted`). Talk while holding **Caps Lock**; without a radio in the inventory or after a job change, it turns off.
- **Calls** (for a phone resource): `lsmp.call("rlx_voice:callStart", a, b)` → id, `lsmp.call("rlx_voice:callEnd", id)`.
- The HUD shows the range, the microphone and the frequency.

> 3D (proximity) voice needs an LS:MP Patreon **Bronze, Silver or Gold** plan of the server owner (with their `Token`); otherwise LS:MP refuses it (code `denied`). The console says so; the radio and calls (channels without a position) work anyway.

---

### IPL: map pieces and interiors (rlx_ipl)

**Standalone** resource (with or without RLX): interiors and map pieces of GTA V, GTA Online and its DLCs (Simeon's dealership, FIB, aircraft carrier, yacht, clubhouses and labs, bunker, hangar, nightclub, casino and penthouse, LS Car Meet, agency...). Catalogue: `rlx_ipl/shared/catalog.lua`; enabled families and language: `rlx_ipl/shared/config.lua`.

- `/ipl list [family]`, `/ipl on|off <id>`, `/ipl group <family> on|off`, `/ipl set <id> <set> on|off`, `/ipl reset` (permission `rlx_ipl.manage`). Kept from one restart to the next.
- The state is an LS:MP **global meta**: every player receives it on arrival and on each change, without sending anything by hand.
- Other resources: `lsmp.call("rlx_ipl:set", id, true)`, `lsmp.call("rlx_ipl:setEntitySet", id, set, true)`; for one player only: `lsmp.emit("rlx_ipl:local", id, true)` on the client.

---

### Vehicles: keys, fuel, seatbelt

| Resource | What the player does |
| --- | --- |
| `rlx_vehiclekeys` | **L**: lock / unlock your vehicles (beep, lights); the server also locks the doors itself. Locked, the trunk stays closed. `/givekeys [player]` lends the keys. Lockpick (`lockpick`): success chance, item broken otherwise. Keys and locks themselves are the core's ([`RLX.GiveVehicleKeys`, `RLX.SetVehicleLocked`](#vehicle-keys-and-locks)): any resource uses them, with or without this one. |
| `rlx_fuel` | Fuel drops with engine revs and vehicle class; at zero, the engine stops. Refuel at the pumps, on foot (Alt, or E in the stations), jerry can. The level follows the vehicle for every player and stays in the garage. API: `lsmp.call("rlx_fuel:get", netId)`, `:set`. |
| `rlx_vehicle` | **B**: seatbelt. Without it, GTA throws you through the windshield on a hard crash (`nativeEject`); RLX also ejects above `ejectSpeed`, in ragdoll (`RLX.Ragdoll`). **F7**: engine, doors, hood, trunk, windows, change seat, speed limiter — you keep driving, the menu is driven with the arrows, Enter and Backspace. |

Stashes: owned vehicles have a **saved** trunk and glovebox; the others (traffic, `/car`) have **temporary** ones, emptied when the vehicle disappears (`Config.Stashes.trunks.anyVehicle`).

---

### Lockable doors (rlx_doorlock)

Doors locked for everyone, opened by the right people. The state is a global meta: every player applies it, even those who arrive later.

- **Config** (`rlx_doorlock/shared/config.lua`): `job` (jobs and gangs, a name or a list), `onDuty`, `minGrade`, `item` (a key card), `citizenids` (owners), `permission` (staff), `autoLock` (seconds), `lockpick = false`. Double doors: two entries in `doors`. The Mission Row police station doors are included as an example.
- **In game**: **E** near the door ("[E] Unlock the door"); only the key holders see it. "Locked" / "Open" is written at the middle of the door (between both leaves of a double door) for everyone. Locked while still open, the door swings shut first, then locks. Alt on a locked door with a `lockpick`: lockpicking.
- **Doors created in game** (permission `rlx_doorlock.manage`): `/doorcreate`, aim at the door (or both leaves): the aimed object is outlined in blue, the chosen leaves in green. **E** to pick, **Enter** to finish, then the form (name, jobs or gangs, item, state, auto-lock). They are saved by the resource, no file to edit. `/doorremove` near a door created in game, `/doors` for the list.
- **API** (other server resources): `lsmp.call("rlx_doorlock:add", def)` (a house, a heist door; not saved), `:setLocked` (`id, bool`), `:isLocked`, `:remove`, `:get`, `:list`. Events: `rlx_doorlock:changed` (`id, locked, source`), `rlx_doorlock:lockpicked` (`source, id`).

---

### Clothes, emotes

- `rlx_clotheshop`: clothing stores, barbers, masks (the `rlx_skin` editor limited to the shop; you pay for what you change, nothing if you cancel). **Wardrobe**: save, wear, delete your outfits; `/outfits`.
- `rlx_emotes`: `/emotes` (menu), `/e <name>` (`/e c` to stop), `/walk` (walk style kept with the character), **X** hands up, **Ctrl** crouch, **G** fall down / get up (also `/ragdoll`).
- `rlx_shops`: Ammu-Nation gun store (`weapon` license), weapons and ammo (`weapon`, `ammoFor` in the config).
