# Changelog

## RLX 0.34.1: items for characters who are not in game

**Items for characters who are not in game**
- `RLX.AddItemOffline(citizenid, item, count, metadata)`, `RLX.RemoveItemOffline(citizenid, item, count, which)` and `RLX.GetInventoryOffline(citizenid)`, in Lua and JavaScript. Same rules as in game: weight, room, unique items. If the character is in game, they go through the `xPlayer`.
- `RLX.Transaction`: `tx.addItem`, `tx.removeItem` and `tx.moveItem` accept the citizenid of a character who is not in game. An item moved keeps its number and its metadata.
- Hooks `addItemOffline` and `removeItemOffline`, event `rlx:offlineItemsChanged`. The two writes need the `items` right.

**Fixes**
- Cash taken from a character who is not in game (`RLX.AddAccountMoneyOffline`, `tx.removeMoney`, `tx.removeAccountMoney`) also counts the banknotes in their pockets: it was refused even when they had enough.

## RLX 0.34.0: nothing lost, nothing doubled

**For your resources:** nothing to change. New: `RLX.Transaction`, `item.uid`, `RLX.DeclareRights`.

**Nothing lost, nothing doubled, even in a crash**
- What changes together is saved together: inventories, accounts, stashes, companies and homes that changed go to the database in one transaction. An item given is never saved with its new owner while the old one still has it.
- A journal on the disk keeps every change within a quarter of a second. The server is cut: the journal is read again at the next start, before anybody can play. The database is down: players keep playing, the changes wait and are written when it comes back. `Config.Save`.
- `RLX.Transaction(function(tx) ... end)`, in Lua and JavaScript: money, items, stashes, companies, vehicles, homes and your own tables, all or nothing. A refusal at any step (no money, no room, a hook, the database) leaves everything as it was.
- The bundled resources use it: bank, dealership, bills, fines, searches, `/pay`, fuel, keys.
- Bags on the ground come back after a restart.

**Every item has an identity**
- Each stack has a number (`item.uid`) and an origin (`item.origin`), kept when it is given, stored, dropped or picked up. `removeItem(name, count, item.uid)` removes that very one.
- A copy of an item held somewhere else is refused, written in the console and in the logs (`rlx:duplicateItem`).
- `RLX.FindItem(uid)`, `RLX.GetItemHistory(uid)`, `rlx item <number>`, `rlx items check`. `Config.ItemIdentity`.

**The rights of each resource**
- `RLX.DeclareRights({ money = "why", items = "why" })`: a resource says what it changes, and gets exactly that. The server owner accepts or refuses each right: `rlx rights`, or the staff panel (F9, Dev). The bundled resources declare theirs.
- `Config.Rights.mode = "strict"`: nothing without a declaration and your agreement. By default (`"open"`), a resource that declares nothing works as before.
- RLX checks which resource is calling: a call made under another resource's name is refused. The core's own events can no longer be imitated either.

**Lists from LSAdmin**
- Items, jobs, gangs, licenses, statuses and accounts can be added or changed from LSAdmin, as JSON (`Items.churro`, `Items.bread.weight`, `Jobs.taxi`, `Accounts.bank.starting`). They are registered again and sent to the players at once; removing the setting puts back what was there.
- Players in game follow a registry change at once, from a setting or from a resource (`RLX.RegisterJob`, `RLX.RegisterItem`...): the name and salary of their job or gang, the names and weights in their inventory, a new account or status.
- `/removeitem` also takes away an item that no longer exists.
- Any table of the configuration takes a JSON object (completed field by field) or a JSON list (replaced whole). An entry of a list is found by its id or name; a plain text replaces a name in several languages.
- `RLX.UseConfig(tables, onChange)` gives the same to every resource, in Lua and JavaScript: its own settings from LSAdmin laid over its tables, live. `rlx_shops` uses it: shops, items and prices from LSAdmin.
- A setting refused while the server runs is said at once in the console and the value before stays. The value of a refused secret (`server.*`) is never repeated, not even in `rlx doctor`, which now also lists the settings of each resource.

**Where RLX's time goes**
- `rlx profile`: for each resource, its calls to RLX function by function, the time its hooks add to the actions, its wait for the database, the slowest queries and the requests of the players. `rlx profile <resource>`, `rlx profile reset`.
- `RLX.GetProfile(resource?)` and `RLX.ResetProfile()` for your own dashboards; the staff panel (F9, Dev) shows the heaviest of each part.
- A query slower than `Config.Dev.slowQueryMs` (250 ms) is reported in the console with its resource. `Config.Dev.profile = false` turns the measures off.

**Fixes**
- Impound: the fee is given back when the vehicle cannot come out.
- Police: a search always takes the item chosen, even if the person moved things meanwhile.
- City hall, locks and key copies, hospital, fuel: refunded when the paper, the key, the care or the fuel cannot be given, even if the player left meanwhile.
- Homes: buying a home or changing its locks needs room for the new key. Without it nothing changes and nothing is paid (the owner could end up with no key at all).
- Clothing store: each piece changed is paid once. A new top could cost two pieces, and two other colours only one.
- Impound: a vehicle that came back in the world while the menu was open is said, instead of nothing happening.
- Enter validates a confirmation and a choice of payment. Notifications no longer cover an open menu.
- Workbench: the price of a recipe shows the name of the account.
- Homes: the keys given are still valid after a restart.
- A character out of the game who receives money at the same moment from two places keeps both.
- Shops: when a price changes while a player has the menu open, the purchase is refused with a message instead of charging the new price.
- The keys shown under a menu follow the language of the server (they were always in French).

## RLX 0.33.1: settings from LSAdmin

**For your resources:** nothing to change.

**Settings from LSAdmin**
- Every setting of RLX can be given through LS:MP: in LSAdmin, with `config set`, in `server.cfg` or in `resources.json` (`"Locale"`, `"Seasons.layer"`, `"server.database.password"`...). They replace the values of RLX's files without editing them: updates never erase them, and a change saved in LSAdmin applies at once.
- The database password can live there: `rlx/server/config.lua` keeps `CHANGE_ME`, the resource folder holds no secret.
- `rlx doctor` lists the settings taken from LS:MP and the ones refused; secrets are never shown. Event `rlx:configChanged` for live changes.

**Vehicles**
- Locks are kept by the LS:MP server for the vehicle's whole life: a locked vehicle stays locked when it streams out and back or when another player drives it.

**LS:MP update**
- Ready for the latest LS:MP server and client. Update your server through LSAdmin so players can connect.

## RLX 0.33.0: living objects

**For your resources:** nothing to change.

**Living objects (RLX Objects)**
- A kind of object is described once (`RLX.DefineObject`): its model, its state, its interactions, what it does over time. RLX saves every object, makes it exist only near the players, shares its state live with them, changes its model with its state and checks every interaction on the server.
- Thousands of objects cost nothing while nobody is around: an object is a game entity only while a player of its dimension is near.
- Interactions show in the targeting only where they are available (`when` on the state), with the job, gang and item rules of the targeting; `consume` takes the item, `ownerOnly` keeps it to the owner.
- Your functions stay in your resource and receive a live object: `obj.state.water = 100` changes it for everyone. Lua and JavaScript.
- For developers: `RLX.DefineObject`, `RLX.SpawnObject`, `RLX.GetObject`, `RLX.GetObjects`, `RLX.GetObjectFromEntity`, `RLX.SetObjectState`, `RLX.MoveObject`, `RLX.RemoveObject`, `RLX.GetObjectTypes`; on the client `RLX.GetObjectFromEntity` and the event `rlx:objectChanged`; hooks `spawnObject`, `interactObject`, `removeObject`; events `rlx:objectSpawned`, `rlx:objectRemoved`, `rlx:objectStateChanged`, `rlx:objectUsed`; module `objects`, `Config.Objects`, table `rlx_objects`.
- An example to copy in `rlx_basics`: a hemp plant, planted from a seed in the inventory, watered, growing in three stages over time, harvested by the one who planted it.
- Some game models are never built in the players' games when the server creates them: RLX notices it and says so in the console and in `rlx doctor`.
- The staff panel (F9, Dev) lists the kinds of objects and their number, goes to the closest of a kind and removes the closest object.

## RLX 0.32.1: clothing collections and the bigger map

**For your resources:** nothing to change. A piece of clothing without a collection works as before.

**Clothes that survive clothing packs**
- A piece of clothing can carry its collection (the pack it comes from) and its index inside it. Unlike the drawable number, they do not move when the server adds clothing packs or loads them in another order: saved skins and uniforms keep their clothes.
- `rlx_skin` saves every skin with its collections, and finds each piece by them when it puts the skin back on.
- `RLX.SetOutfit` dresses by collection when a piece has one (`{ d, t, c, l }`); the `setOutfit` hook sees `c` and `l`.
- For developers (client): `RLX.StampClothes`, `RLX.GetClothingRef`, `RLX.GetClothingDrawable`.
- Fix: `rlx_skin` brought drawable numbers above 1000 back to 1000; with clothing packs they go up to 65535.

**A bigger map**
- `RLX.SetPlayerCoords` moves players with LS:MP's own player move: anywhere on the map, heading and vehicle included.
- A position that is not a finite number is refused.

**LS:MP update**
- Ready for the latest LS:MP server and client (new network protocol): update your server through LSAdmin so players can connect.
- Documentation: the server functions that read a vehicle (`lsmp.getVehicleProperties`, `lsmp.getVehicleMods`, `lsmp.getVehicleNumberPlateText`) report what a player's game says, and why keys, garages and trunks keep relying on the plate RLX gives (`RLX.GetVehiclePlate`).

## RLX 0.32.0: languages, tickets and snow

**For your resources:** nothing to change. Every resource written for 0.31 runs as it is.

**Reports and tickets, in the core**
- `/report <message>` opens a ticket, kept in the database: it survives a restart. The staff claims it, **answers** (the player reads it in the chat and answers back with `/reportreply`), closes it with a note. A player who left reads the answers they missed when they come back. `/report` alone lists your open tickets.
- Your resources open tickets too: an anticheat, a refund request, a "report a bug" button... `RLX.CreateReport(nil, { message, category, target, data })`.
- Categories, each one for the staff that has its permission: `RLX.RegisterReportCategory`, `Config.Reports.categories`.
- For developers: `RLX.CreateReport`, `RLX.GetReport`, `RLX.GetReports`, `RLX.GetPlayerReports`, `RLX.ClaimReport`, `RLX.ReplyReport`, `RLX.CloseReport`, hooks `createReport`, `claimReport`, `replyReport`, `closeReport`, events `rlx:reportCreated` and `rlx:reportUpdated`, module `reports`, `Config.Reports`, log category `reports` (its own Discord webhook).
- The staff panel (F9, Reports) shows the tickets of the core with their category and the whole conversation, and answers from there.

**Versions and compatibility**
- A resource says which RLX it needs: `RLX.Require("0.32.0")`. On an older RLX, the console says it at start, with the version to install.
- `RLX.HasFunction("CreateReport")`: a resource can use a newer feature when it is there and do something else on an older server.
- Old function names still work, and each resource that calls one is told once, with the new name.
- `rlx compat` in the console: for each resource, the RLX it needs, its library, the old names it calls, the unknown functions. `rlx doctor` reports the problems.
- Our promise, written in the README: nothing is removed or renamed without the old name still working.

**Seasons and snow**
- A real layer of snow on the ground, the roads and the roofs, the same for every player: feet and wheels leave tracks, it falls and melts slowly, and players who arrive later see it as it is. The game's own snow comes with it.
- Seasons (winter, spring, summer, autumn): each one sets the snow and its own weathers. Manual (`/season winter`, kept across restarts) or calendar (`/season auto`: the real date picks the season).
- The layer costs frames on modest graphics cards: a season can use the light snow for everyone (`layer = false`). By default every player sees the same snow and the same tracks; a server can let each player turn the layer off on their own screen (`Config.Seasons.playerChoice`, then `/snowlayer off`).
- `/snow on|off [seconds]`, `/snow depth <cm>`, `/snow clear` (fresh snow), and a *Season and snow* block in the staff panel (F9, Server).
- For developers: `RLX.SetSeason`, `RLX.GetSeason`, `RLX.GetSeasons`, `RLX.SetSnow`, `RLX.GetSnow`, `RLX.ClearSnowTracks`, events `rlx:seasonChanged` and `rlx:snowChanged`, module `seasons`, `Config.Seasons`.

**Inventory**
- Item pictures: drop a file named after the item in `rlx_inventory/web/img/`, in `.png`, `.webp`, `.jpg` or `.svg`. Nothing else to declare. The window remembers what it found, so it no longer asks for missing files each time it opens.

**Languages**
- RLX now speaks Spanish, Portuguese (Brazil) and German too: the framework and every bundled resource, texts and names (items, weapons, jobs, shops, emotes, interiors...). Set `Config.Locale` to `"es"`, `"pt"` or `"de"`.
- Your own texts, for any resource, without editing it: `rlx/locales/custom.lua`. Updates never replace it.
- `rlx locales` in the server console: what each resource still has to translate, per language. `rlx locales <code> template` writes the files to start a new language.
- Plurals (`"{1} {1|item|items}"`) and numbers with the separators of each language, in the pages too (HUD, inventory, characters, staff panel).
- For translators: the names written in configs are translated in `locales/<code>.lua` (`Labels.<code>`), by their English name. No config to edit.
- `rlx_ipl` is in English by default, like the rest of RLX.

**Interface**
- A page that crashes again and again (HUD, inventory, chat, menus...) is loaded again by itself. LS:MP gives up on a page after repeated crashes, which left the interface gone until the player restarted the game. Your own pages get the same with `RLX.KeepPage(page, url)`.
- Cinema mode: a camera path (`RLX.PlayCamera`) now hides the RLX HUD, the chat and the notifications too, not only GTA's HUD. For your own films: `RLX.SetCinemaMode(true)` and `RLX.IsCinemaMode()` (client).

**Fixes**
- A stuck database server (it accepts the connection, then never answers) no longer leaves RLX waiting in silence: a query fails after 60 seconds (`queryTimeoutMs`), and the console says when the database has not answered 15 seconds after the start.
- Tested on LS:MP 0.7.6.

## RLX 0.31.0: built for developers

**Types for your editor**
- `rlx/types/rlx.lua` (Lua language server) and `rlx/types/rlx.d.ts` (TypeScript) describe every function of the API (367, server and client), the `xPlayer` object, the data of every hook, the events and the error codes: completion, documentation on hover, type checks. One line in Visual Studio Code to turn it on.
- The `xPlayer` getters say what they return (`getMoney` a number, `getJob` the job with its grade, `getAccount` the account...): a typo in a field is underlined.
- They are built from the code and the documentation, and the release checks they match: they cannot fall behind.

**JavaScript and TypeScript**
- A real library for JavaScript resources, `@rlx/lib/rlx.js` (server and client): `await RLX.GetPlayer(source)`, `await xPlayer.addMoney(100)`, `RLX.RegisterUsableItem`, `RLX.AddPoint`, `RLX.AddTarget`, `RLX.RegisterCommand`, `RLX.On`… with the same names as in Lua.

**Error codes**
- Every failure has a stable code, whatever the language or the wording: `RLX.GetLastError()` returns it with the message (`not_enough_money`, `inventory_full`, `refused`, `module_disabled`…). The message returned stays the same, so nothing changes for existing resources.
- A hook's reason gives its own code (`return false, "closed at night"` gives `closed_at_night`).
- The last error messages still in French are now in English, console messages included.

**23 new hooks**
- Money: `transferMoney` (amount, fee and reason can be changed). `RLX.TransferMoney` now also returns what was really moved, `{ amount, fee }`, and the bank tells the player the fee a hook added.
- Homes: `sellProperty`, `givePropertyKey`, `removePropertyKey`, `changePropertyLocks`, `lockProperty`.
- Vehicles: `giveVehicleKeys`, `removeVehicleKeys`, `storeVehicle`, `setVehicleOwner`, `removeVehicle`.
- Papers and cards: `issueDocument` (ID card, license cards, registration papers, badge), `issueBankCard`.
- Players: `revive`, `logout`, `teleport`, `setInstance`, `setSkin`, `setOutfit`, `setName`, `setStatus`, `runCommand` (a command typed in the chat).
- RLX now has 64 hooks.
- `setOutfit` always gives the outfit in one form, `{ components = { c11 = { d, t } }, props = { p0 = { d, t } } }`; `setStatus` gives the value already within its bounds.
- Tables with holes (`{ [3] = ..., [11] = ... }`), which LS:MP cannot send between resources, now reach the hooks and come back from them.

**Developer tools**
- `rlx doctor` in the server console: database, bridge, modules, facade resources, capabilities, player verification, hooks, slow hooks, calls to functions that do not exist.
- `rlx stats`: calls, failures by code and average time per resource (calls that wait for the player, like a menu, are left out of the average).
- `rlx trace <resource>`: every call of a resource to RLX, live, with its result.
- A hook slower than `Config.Dev.slowHookMs` (5 ms) is reported in the console: it slows the action it watches.

## RLX 0.30.0: money and homes

**New in the core**
- **Homes** (`properties` module, table `rlx_properties`): properties with an owner, key holders, a lock and a price, each with its own instance, so two owners of the same interior never meet. A player who leaves the game at home comes back inside. Each home has its own storage (`property:<id>`). `RLX.AddProperty`, `RLX.BuyProperty`, `RLX.SellProperty`, `RLX.EnterProperty`, `RLX.ExitProperty`, `RLX.GivePropertyKey`, `RLX.SetPropertyLocked`, `RLX.AddPropertyInterior`… Five interiors are included (`Config.Properties.interiors`).
- **Statements** (`transactions` module, table `rlx_transactions`): every movement of the bank and company accounts, with the balance after it and the other party. `RLX.GetTransactions`, `RLX.GetSocietyTransactions`, `xPlayer.getTransactions`, and `RLX.RegisterMoneyReason` for readable labels.
- **Transfers**: `RLX.TransferMoney(from, to, amount, opts)` between players (in game or not) and companies, with an optional fee; both statements name the other party.
- **Shops** (`shops` module): `RLX.RegisterShop` once on the server, then `RLX.OpenShop`, `RLX.BuyFromShop`, `RLX.SellToShop`. Shops that sell or buy (a pawn shop), stock, licenses, jobs, a company that cashes the money, weapons and ammo. Hooks `buyItem` and `sellItem`.
- **Account numbers** (`banking` module, table `rlx_bank_accounts`): every character and company has an IBAN with real check digits (a typo is refused). `RLX.TransferMoney` sends to an IBAN; `RLX.GetIban`, `RLX.GetIbanOwner`, `xPlayer.getIban`.
- **Real-life objects are items**:
  - car keys (`car_key`, naming their plate): whoever holds one locks the vehicle; the owner gets one when the vehicle comes out; used from the inventory, it is the remote;
  - house keys (`house_key`): copies, and new locks that make every older key useless (`RLX.ChangePropertyLocks`);
  - bank cards (`bank_card`): for the ATMs, only for their holder; a new card cancels the old ones (`RLX.IssueBankCard`, `RLX.GetBankCard`).
  - papers (`documents` module): the ID card shows its holder even in someone else's pocket, a card for each license (given with it, taken back when revoked), registration papers for each vehicle bought; new papers at the city hall (`rlx_basics`).
- **Vehicle keys and locks** are now in the core: `RLX.GiveVehicleKeys` (an item, or temporary keys), `RLX.RemoveVehicleKeys`, `RLX.HasVehicleKeys`, `RLX.GetVehicleKeys`, `RLX.SetVehicleLocked`, `RLX.IsVehicleLocked`, hook `lockVehicle`.
- **Keys by job in the game settings** (Esc > Settings > Key Bindings): each key reads "Group · Action", in group order; the keys of a job are declared only for its players, the staff keys only for the staff. Every action of the job menu (F6) is now also a key of its job (bound by the player, or `key` in `RLX.RegisterJobAction`). `RLX.RegisterKeyAction` takes `{ job, permission }`.
- Inventory: one copy of an item can carry its own name, description and details (`metadata.label`, `description`, `info`); an item taken from a stash or the ground goes into the box it is dropped on; the drawn icons have their own colours.
- The license names are in English and French.
- **Money carried is items**: cash (`cash`) and dirty money (`dirty_money`) are banknotes in the inventory (`item` in `Config.Accounts`), given, dropped, stored and stolen like any item; the cash balance is what the player carries. Existing balances become banknotes at the next connection.
- More real objects as items: handcuffs (needed to cuff), the bulletproof vest (used: full armor; at the police armory and Ammu-Nation), the job badge (shows who you are, and says "Revoked" once out of the job).
- Inventory: double click works everywhere (take all from a stash or the ground, deposit all, use).
- New hooks `lockVehicle`, `buyItem`, `sellItem`, `enterProperty`, `buyProperty`, and the events that go with them (see the documentation).
- Every error message of the API is now in English.

**Bundled resources**
- New: `rlx_properties`, the homes: doors, blips (for sale, and your own), buy, visit, ring the bell, police search, a locksmith for lost keys, the menu at the inside door (storage, wardrobe, copy of the key, new locks, lock, sell back), and `/property` for the staff to create homes in game.
- `rlx_bank`: your IBAN, transfers to an IBAN with the beneficiary's name shown first, a statement at every bank and ATM, bank cards at the counter, the ATMs ask for your card.
- `rlx_society`: the company's IBAN, transfers from the company, the company statement in the boss menu.
- `rlx_vehiclekeys`: `/givekeys` hands your key over; a key used from the inventory locks or unlocks its vehicle from afar.
- `rlx_admin` (F9) and `rlx_dispatch` (J): their keys only for the staff, and for the jobs that receive calls.
- `rlx_hud`: redesigned, right of the minimap: the job and gang with their grade (always shown), the cash and the bank, and round gauges with icons (health, armor, hunger, thirst, stress, voice, radio). GTA's own money display and the Rockstar Editor's recording indicator are hidden.
- `rlx_police`: the armory hands out handcuffs, a vest and the badge as items.
- `rlx_shops`: built on the new shop API, and a pawn shop that buys from players.
- `rlx_vehiclekeys`: uses the core's keys and locks; its older calls still work.

**LS:MP 0.7.2** (still works on 0.7.1)
- Client blips removed with `RLX.RemoveBlip` are really deleted (LS:MP 0.7.2 lets `removeBlip` work); on 0.7.1, they are still hidden and reused.
- The countdown keeps its game screen between two numbers: LS:MP 0.7.2 now really releases it.
- The server console says once when players are not verified by LS:MP (`VerifyLsmpIntegrity`). Characters belong to an LS:MP account, so turn verification on before opening a public server: it needs a `Token` and is free on every LS:MP plan.

## RLX 0.29.1

- Inventory: an item without a picture now shows a line icon drawn for RLX (food, drinks, care, phone, radio, papers, keys, tools, fuel, money, weapons, ammo...), chosen from the item's name or its weapon kind. Pick one yourself with `icon` in the item definition: `RLX.RegisterItem("donut", { label = "Donut", icon = "bread" })`.
- English is the default language (`Config.Locale = "en"`); the accounts and statuses have their names in English and French.

## RLX 0.29.0: first public beta

The first public version of RLX, a free RP framework for LS:MP (0.7.1 or later).

**What is in it**
- The core (`rlx`): accounts, characters, money, jobs, gangs, items, weapons, vehicles, companies, statuses, licenses, interaction points, commands, logs and saving, with hooks and more than 50 events.
- 28 bundled resources built on the public API only: interface, identity, appearance, inventory, HUD, death, whitelist, chat, police, EMS, dispatch, staff panel, shops, bank, garage, companies, bills, dealership, targeting, voice, vehicle keys, doors, fuel, vehicle menu, clothes, emotes and interiors.
- Modules: each part of the core turns off with one line in `Config.Modules`.
- Every bundled resource can be removed or replaced by your own.
- English and French built in.
- Each resource declares the LS:MP capabilities it needs, and the server console says when one is not granted.

**Good to know for this beta**
- Items have no pictures yet: the inventory shows their initials. Add yours in `rlx_inventory/web/img/` (png or svg).
- With an empty weapon, the trigger animation can still play now and then (no shot is fired).
- Feedback and bug reports are welcome on the community Discord.
