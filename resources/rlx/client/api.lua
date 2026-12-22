-- RLX (client): what the framework offers to the other client resources
-- (client-side lib/rlx.lua: RLX.GetPlayerData(), RLX.ShowNotification()...).
-- Every F.xxx function is called RLX.Xxx(...) from another resource.
-- Same bridge as on the server: local event "rlx:req", answer on
-- "rlx:res:<resource>"; or lsmp.call("rlx:api", "<resource>", "<function>", args).

if lsmp.gameType() ~= "MP" then return end

ClientAPI = { fns = {} }
local F = ClientAPI.fns

---------------------------------------------------------------------------
-- Player
---------------------------------------------------------------------------

-- Is the local player's character in game?
F.isLoaded = function() return Client.data ~= nil end

-- The property this player is inside ({ id, label, interior, spawn, stash, wardrobe, owner, access }), or nil.
-- Local events rlx:propertyEntered (info) and rlx:propertyExited (id).
local currentProperty = nil
lsmp.onServer("rlx:propertyEntered", function(info)
  currentProperty = type(info) == "table" and info or nil
  lsmp.emit("rlx:propertyEntered", info)
end)
lsmp.onServer("rlx:propertyExited", function(id)
  currentProperty = nil
  lsmp.emit("rlx:propertyExited", id)
end)
lsmp.onServer("rlx:propertyChanged", function(id) lsmp.emit("rlx:propertyChanged", id) end)
F.getCurrentProperty = function() return currentProperty and Util.deepCopy(currentProperty) or nil end
F.getPlayerData = function() return Client.data and Util.deepCopy(Client.data) or nil end
F.getShared = function() return Client.shared and Util.deepCopy(Client.shared) or nil end
F.getJob = function() return Client.data and Util.deepCopy(Client.data.job) or nil end
F.getGang = function() return Client.data and Util.deepCopy(Client.data.gang) or nil end
-- Is the local player dead (waiting for help or the respawn)?
F.isDead = function() return Client.dead == true end

-- The balance of an account of the local player ("money", "bank"...).
F.getAccountMoney = function(_, name)
  if not Client.data then return 0 end
  for _, a in ipairs(Client.data.accounts) do if a.name == name then return a.money end end
  return 0
end

-- How many of an item the local player carries.
F.getItemCount = function(_, name)
  if not Client.data then return 0 end
  local n = 0
  for _, it in ipairs(Client.data.inventory) do if it.name == name then n = n + it.count end end
  return n
end

-- A saved value of the local player's character (statuses, licenses...).
F.getMeta = function(_, key)
  if not Client.data then return nil end
  if key == nil then return Util.deepCopy(Client.data.metadata) end
  return Util.deepCopy(Client.data.metadata[key])
end
-- A status of the local player (hunger, thirst...).
F.getStatus = function(_, name) return Client.data and Util.toNumber(Client.data.metadata[name]) or nil end
-- Does the local player have this license?
F.hasLicense = function(_, name)
  local l = Client.data and Client.data.metadata.licenses
  return type(l) == "table" and l[name] ~= nil
end
-- The weapons of the local player.
F.getLoadout = function() return Client.data and Util.deepCopy(Client.data.metadata.loadout or {}) or {} end
F.getItems = function() return Client.shared and Util.deepCopy(Client.shared.items) or {} end
F.getJobs = function() return Client.shared and Util.deepCopy(Client.shared.jobs) or {} end

-- A value of the shared config (a copy): RLX.GetConfig("Death").
F.getConfig = function(_, key)
  if key == nil then return Util.deepCopy(Config) end
  return Util.deepCopy(Config[key])
end
F.isModuleEnabled = function(_, name) return Modules.on(name) end
F.getLocale = function() return Config.Locale or "en" end
-- The version of RLX.
F.getVersion = function() return { framework = Util.VERSION, lib = Util.VERSION } end
-- Does RLX have this client function? RLX.HasFunction("SetCinemaMode").
F.hasFunction = function(_, name)
  if type(name) ~= "string" or name == "" then return false end
  local n = name:sub(1, 1):lower() .. name:sub(2)
  return F[n] ~= nil or ClientAPI.ALIASES[n] ~= nil
end
-- The calling resource needs this RLX version or a later one: true when it runs, and the version it runs.
F.require = function(from, version)
  local fine = not Util.versionOlder(Util.VERSION, tostring(version or ""))
  if not fine then lsmp.warn(("[RLX] %s needs RLX %s or later; this server runs %s"):format(tostring(from), tostring(version), Util.VERSION)) end
  return fine, Util.VERSION
end
-- The languages the framework has texts for: { { code = "en", name = "English" }, ... }.
F.getLocales = function() return I18n.available() end
-- The texts the server owner changed for a resource (rlx/locales/custom.lua): { texts = { <lang> = { key = text } }, labels = { <lang> = { English = name } } }.
F.getCustomTexts = function(from, res)
  local c = type(CustomTexts) == "table" and CustomTexts or {}
  return { texts = Util.deepCopy(c[res or from] or {}), labels = Util.deepCopy(c.labels or {}) }
end
-- A number with the separators of the server's language: 1234.5 -> "1,234.5" (en), "1 234,5" (fr).
F.formatNumber = function(_, n, decimals) return I18n.number(n, decimals) end
-- The season set by the server ("winter", "none"...).
F.getSeason = function()
  local s = lsmp.getGlobalMeta("rlx:season")
  return type(s) == "string" and s or "none"
end
-- The server's snow: { enabled, native, depth, coverage, tracks }, and whether this game can draw the layer.
F.getSnow = function()
  local s = lsmp.getGlobalMeta("rlx:snow")
  return type(s) == "table" and s or { enabled = false }, Seasons ~= nil and Seasons.snowSupported()
end
-- The weapon in hand (items mode): { weapon, label, kind, ammo, clip, spare } or false.
-- Changes arrive with the local event "rlx:weaponState".
F.getWeaponState = function() return Client.getWeaponState and Client.getWeaponState() or false end

---------------------------------------------------------------------------
-- Screen providers (facade resources)
---------------------------------------------------------------------------

F.registerProvider = function(from, kind) return Client.registerProvider(kind, from) end
F.getProviders = function()
  local out = {}
  for kind in pairs(Client.providers) do out[kind] = Client.provider(kind) end
  return out
end

---------------------------------------------------------------------------
-- Player actions (the server checks everything)
---------------------------------------------------------------------------

F.notify = function(_, text, kind, ms) Client.notify(text, kind, ms); return true end

local function server(name, ...)
  local res, err = lsmp.callServer(name, ...)
  if not res then return false, err end
  if not res.ok then return false, res.err end
  return res.data == nil and true or res.data
end

F.useItem = function(_, slot) return server("rlx:useItem", slot) end
-- The inventory window: move a stack to a box of the grid, split it, drop it.
F.moveItem = function(_, slot, toPos) return server("rlx:moveItem", slot, toPos) end
-- Splits a stack of the local player's inventory: (slot, count, toPos).
F.splitItem = function(_, slot, count, toPos) return server("rlx:splitItem", slot, count, toPos) end
F.dropItem = function(_, slot, count) return server("rlx:dropItem", slot, count) end
F.getNearbyDrop = function() return server("rlx:nearDrop") end
F.giveItem = function(_, target, slot, count) return server("rlx:giveItem", target, slot, count) end
F.giveMoney = function(_, target, amount) return server("rlx:giveMoney", target, amount) end
F.respawn = function() return Death.respawn() end
F.saveSkin = function(_, skin) return server("rlx:saveSkin", skin) end

-- Stashes: the inventory window shows them next to the inventory.
F.openStash = function(_, id) return server("rlx:openStash", id) end
F.stashDeposit = function(_, slot, count) return server("rlx:stashMove", "deposit", slot, count) end
-- toPos (optional): the box of the player's grid where it goes.
F.stashTake = function(_, slot, count, toPos) return server("rlx:stashMove", "take", slot, count, toPos) end
F.closeStash = function()
  if not Client.stash then return true end
  Client.stash = nil
  return server("rlx:closeStash")
end
F.getOpenStash = function() return Client.stash and Util.deepCopy(Client.stash) or nil end
F.getVehicleStash = function() return Game.getVehicleStash() end

-- Targeting (rlx_target or yours): the options for an aimed entity, then the choice.
-- info = { type = "vehicle"|"ped"|"player"|"object", model, distance, plate, netId, player, coords }
F.getTargetOptions = function(_, info) return Extras.targetOptions(info) end
F.getTargetDebug = function() return Extras.targetDebug() end
-- Shows why targeting options appear or not (debugging).
F.setTargetDebug = function(_, info) Extras.setTargetDebug(info); return true end
F.runTarget = function(_, key, info)
  if type(info) ~= "table" then return false end
  return server("rlx:target", key, { netId = info.netId, player = info.player, model = info.model, coords = info.coords and Util.vec(info.coords) or nil })
end

-- Keys (client/keys.lua): RLX.OnKey / RLX.IsKeyDown for the presses;
-- RLX.GetKey("crouch") -> the game control under the key (or nil).
F.getKey = function(_, name) return Keys.control(name) end
-- The key a key action is bound to.
F.getKeyBinding = function(_, name) return Keys.binding(name) end
F.getKeyLabel = function(_, name) return Keys.display(name) end
F.getKeyActions = function() return Keys.list() end
-- Press / release (lib: RLX.OnKey, RLX.IsKeyDown read the "rlx:key" event).
F.isKeyDown = function(_, name) return Keys.down[name] == true end
-- The key in effect for the player ("F5", "Ctrl+N"...), the game settings included.
F.getEffectiveKey = function(_, name) return Keys.effective(name) end
-- Are the keys in the game's settings (Esc > Settings > Key Bindings)?
F.usesNativeKeys = function() return Keys.native == true end
-- Binds a key action to a key (only without the game's key settings).
F.setKey = function(_, name, id) return Keys.set(name, id) end
-- opts (optional): { job = "police" | { police = 2 }, onDuty = true, permission = "rlx.admin" }:
-- the key exists only for those players (and only they see it in the game settings).
F.registerKeyAction = function(from, name, label, default, group, opts)
  opts = type(opts) == "table" and opts or {}
  return Keys.addAction({ name = name, label = label, default = default, group = group,
    job = opts.job, onDuty = opts.onDuty, permission = opts.permission }, from)
end
F.openSettings = function() return Keys.openSettings() end

-- Player settings, kept with their account: RLX.SetSetting("hud.street", false).
F.getSetting = function(_, key)
  if key == nil then return Util.deepCopy(Client.settings) end
  return Util.deepCopy(Client.settings[key])
end
F.setSetting = function(_, key, value) return Keys.setSetting(key, value) end

-- On-screen card (no focus) and character portrait.
F.showCard = function(_, card) return Extras.card(card) end
F.takePhoto = function() return Extras.takePhoto() end

-- Opens the inventory / appearance editor of the resource in charge.
F.openInventory = function() lsmp.emit("rlx:inventory:open"); return Client.provider("inventory") ~= nil end
-- Closes the inventory window of the local player.
F.closeInventory = function() lsmp.emit("rlx:inventory:close"); return true end
F.openSkinMenu = function(_, opts)
  if not Client.provider("skin") then return nil, E("no_skin_resource") end
  local res, err = lsmp.call({ name = "rlx:skin:open", timeoutMs = 300000 }, type(opts) == "table" and opts or {})
  if err or res == lsmp.null then return nil, err end
  return res
end

-- For a character screen (rlx_identity or yours).
F.selectCharacter = function(_, id) return Characters.select(id) end
F.createCharacter = function(_, input) return Characters.create(input) end
F.deleteCharacter = function(_, id) return Characters.delete(id) end
F.getSession = function() return Characters.session end

-- Moves the local player: (x, y, z, heading, findGround).
F.teleport = function(_, x, y, z, heading, findGround)
  return Client.teleport(Util.toNumber(x), Util.toNumber(y), Util.toNumber(z), Util.toNumber(heading), findGround == true)
end

---------------------------------------------------------------------------
-- Interface (relayed to the "ui" resource, client/ui.lua)
---------------------------------------------------------------------------

-- Opens a menu: { title, items }. Waits: the chosen value, or nil.
F.openMenu = function(_, opts) return UIK.menu(opts) end
-- Asks the local player to fill a form. Waits: the values, or nil.
F.input = function(_, opts) return UIK.input(opts) end
-- Asks the local player yes or no: { title, text }. Waits for the answer.
F.confirm = function(_, opts) return UIK.confirm(opts) end
-- Shows a progress bar. Waits: true when done, false if cancelled.
F.progressBar = function(_, opts) return UIK.progress(opts) end
F.skillCheck = function(_, opts) return UIK.skillCheck(opts) end
F.openRadial = function(_, opts) return UIK.radial(opts) end
-- On-screen timer (top of the screen): RLX.ShowTimer({ id, label, seconds }), RLX.HideTimer(id).
F.showTimer = function(_, def) if type(def) ~= "table" then return false end lsmp.emit("rlx:ui:timer", def); return true end
-- Hides a timer of the local player.
F.hideTimer = function(_, id) lsmp.emit("rlx:ui:timer", { id = tostring(id or "timer"), hide = true }); return true end
-- GTA's big message on this player's screen: RLX.ShowBigMessage({ title, text, duration, style = "big" | "mid" }).
F.showBigMessage = function(_, def) return ClientFx.bigMessage(type(def) == "table" and def or { title = tostring(def or "") }) end
-- Puts a waypoint on the map.
F.setWaypoint = function(_, coords) if type(coords) ~= "table" then return false end setNewWaypoint(coords.x + 0.0, coords.y + 0.0); return true end
-- 0.21: camera paths, dialogs with a character, GTA's countdown (client/cinema.lua).
F.playCamera = function(_, def) return Cinema.play(def) end
F.stopCamera = function() return Cinema.stop() end
-- Cinema mode (for a film or a trailer): GTA's HUD and every RLX page hidden until false.
F.setCinemaMode = function(_, on) return Cinema.setMode(on == true) end
F.isCinemaMode = function() return Cinema.mode == true end
F.openDialog = function(_, opts) return UIK.dialog(opts) end
F.showCountdown = function(_, def) return Cinema.countdown(def) end
-- Stops the progress bar shown to the local player.
F.cancelProgressBar = function() return UIK.cancelProgress() end
F.showTextUI = function(_, text) return UIK.showTextUI(text) end
-- Hides the help text of the local player.
F.hideTextUI = function() return UIK.hideTextUI() end
F.showKeyHints = function(_, list) return Client.showKeyHints(list) end
F.hideKeyHints = function() return Client.showKeyHints(nil) end

---------------------------------------------------------------------------
-- Points and blips of a client resource (client/points.lua)
---------------------------------------------------------------------------

F.addPoint = function(from, def) return Points.addClient(def, from) end
F.removePoint = function(from, id) return Points.removeClient(id, from) end
F.addBlip = function(from, def) return Points.addClientBlip(def, from) end
F.removeBlip = function(from, id) return Points.removeClientBlip(id, from) end

---------------------------------------------------------------------------
-- Game tools (client/game.lua)
---------------------------------------------------------------------------

F.getClosestPlayer = function(_, maxDistance) return Game.getClosestPlayer(Util.toNumber(maxDistance)) end
F.getPlayersInRadius = function(_, radius) return Game.getPlayersInArea(Util.toNumber(radius)) end
F.getClosestVehicle = function(_, maxDistance) return Game.getClosestVehicle(Util.toNumber(maxDistance)) end
-- The vehicle the player sits in: netId (nil on foot).
F.getCurrentVehicle = function()
  local veh = CurrentVehicle(playerPedId())
  if veh == 0 then return nil end
  local ok, id = pcall(lsmp.getNetIdFromEntity, veh)
  return ok and id or nil
end
F.isInVehicle = function() return CurrentVehicle(playerPedId()) ~= 0 end
F.getVehicleProperties = function(_, netId)
  local veh = netId and lsmp.getEntityFromNetId(netId) or CurrentVehicle(playerPedId())
  return Game.getVehicleProperties(veh)
end
-- Applies looks to a vehicle (netId or handle, props).
F.setVehicleProperties = function(_, netId, props)
  local veh = lsmp.getEntityFromNetId(netId)
  return Game.setVehicleProperties(veh, props)
end
-- What the camera looks at: { hit, position, normal, entity, type, netId, model, distance }.
F.raycastCamera = function(_, maxDistance, opts) return Place.raycast(maxDistance, opts) end
-- The entity the camera looks at (handle), its type and netId; opts.types filters.
F.getAimedEntity = function(_, maxDistance, opts)
  local hit = Place.raycast(maxDistance or 8.0, opts)
  if not hit.entity then return nil end
  return hit.entity, { type = hit.type, netId = hit.netId, model = hit.model, position = hit.position, distance = hit.distance }
end
-- The middle of an entity's model (a door's center, not its hinge).
F.getEntityCenter = function(_, entity, model) return Place.center(Util.toInt(entity), Util.toInt(model)) end
-- The model of a game handle, without the crash of getEntityModel on some
-- raycast entities (networked entity, or the picker at the screen center).
F.getEntityModelSafe = function(_, entity) local okN, id = pcall(lsmp.getNetIdFromEntity, entity); return Place.modelOf(Util.toInt(entity), okN and id or nil) end
-- Placement mode: RLX.PlaceObject("prop_tool_bench02", { maxDistance = 6 }) -> spot or nil.
F.placeObject = function(_, model, opts) return Place.object(model, opts) end
F.isPlacing = function() return Place.active end
-- Plays an animation on the local player: (dict, clip, { flag, duration }).
F.playAnim = function(_, dict, clip, opts) return Game.playAnim(dict, clip, opts) end
-- Stops the animation of the local player.
F.stopAnim = function() return Game.stopAnim() end
-- Loads a game model on the local player's game (waits).
F.requestModel = function(_, model, timeoutMs) return Game.requestModel(model, timeoutMs) end

-- RLX.Ragdoll(4000, { direction = { x, y, z }, velocity = { x, y, z }, type = 0 }):
-- the player falls. Checked frame by frame; if the game refuses (LS:MP sync,
-- a task in the way), the server applies it (lsmp.setPedToRagdoll).
local function ragdollSelf(ms, opts)
  local ped = playerPedId()
  local dir, vel = Util.vec(opts.direction), Util.vec(opts.velocity)
  local kind = Util.toInt(opts.type) or 0
  pcall(function() setPedCanRagdoll(ped, true) end)
  local took = false
  for i = 1, 8 do
    if not took then
      if dir then
        pcall(function() setPedToRagdollWithFall(ped, ms, ms, kind, dir.x, dir.y, dir.z, Util.toNumber(opts.groundHeight) or 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0) end)
      else
        pcall(function() setPedToRagdoll(ped, ms, ms, kind, false, false, false) end)
      end
    end
    if vel and i <= 4 then pcall(function() setEntityVelocity(ped, vel.x, vel.y, vel.z) end) end
    lsmp.wait(0)
    local ok, r = pcall(function() return isPedRagdoll(ped) end)
    took = took or (ok and r == true)
    if took and (not vel or i >= 4) then return true end
  end
  if took or opts.fromServer then return took end
  local res = lsmp.callServer("rlx:ragdollSelf", ms, { direction = dir, type = kind })
  return type(res) == "table" and res.ok == true
end
F.ragdoll = function(_, ms, opts)
  ms = Util.clamp(Util.toInt(ms) or 3000, 100, 60000)
  opts = type(opts) == "table" and opts or {}
  lsmp.createThread(ragdollSelf, ms, opts)
  return true
end
F.isRagdoll = function() local ok, r = pcall(function() return isPedRagdoll(playerPedId()) end); return ok and r == true end
lsmp.onServer("rlx:ragdoll", function(ms, opts) F.ragdoll(nil, ms, opts) end)

-- Instances (RLX.SetPlayerInstance on the server): RLX.On("instanceChanged", function(id, from) end).
F.getCurrentInstance = function() return lsmp.getPlayerDimension(Client.me or lsmp.getLocalPlayer()) end
lsmp.onServer("rlx:instanceChanged", function(id, from) lsmp.emit("rlx:instanceChanged", id, from) end)

-- Relays of the server functions (RLX.PlayPlayerAnim, RLX.FreezePlayer) on an LS:MP without setters.
lsmp.onServer("rlx:playAnim", function(dict, clip, opts) lsmp.createThread(function() Game.playAnim(dict, clip, opts) end) end)
lsmp.onServer("rlx:stopAnim", function() Game.stopAnim() end)
lsmp.onServer("rlx:setFrozen", function(on) freezeEntityPosition(playerPedId(), on == true) end)

-- RLX.CapturePlayerView (server): an image of what this player's game shows
-- (LS:MP camera capture: a camera at the place of the game's camera, rendered
-- in a frame the player does not see; no interface on it).
lsmp.onCall("rlx:capture", function(opts)
  opts = type(opts) == "table" and opts or {}
  local capture = (function() local ok, f = pcall(function() return lsmp.captureCamera end); return ok and f or nil end)()
  if type(capture) ~= "function" then return { err = "unavailable" } end
  local pos, rot = getGameplayCamCoord(), getGameplayCamRot(2)
  local okF, fov = pcall(getGameplayCamFov)
  local cam = createCamWithParams("DEFAULT_SCRIPTED_CAMERA", pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, okF and fov or 50.0, false, 0)
  if not cam or cam == 0 then return { err = "no camera" } end
  local ok, res, err = pcall(capture, cam, {
    width = Util.clamp(Util.toInt(opts.width) or 960, 16, 1920), height = Util.clamp(Util.toInt(opts.height) or 540, 16, 1080),
    format = opts.format == "webp" and "webp" or "jpeg", quality = Util.clamp(Util.toInt(opts.quality) or 70, 10, 100), dataUrl = true, settleFrames = 1,
  })
  pcall(destroyCam, cam, false)
  if not ok then return { err = tostring(res) } end
  if not res or not res.dataUrl then return { err = tostring(err or "?") } end
  return { image = res.dataUrl, width = res.width, height = res.height }
end)

---------------------------------------------------------------------------
-- Clothing collections (LS:MP): a piece of clothing is saved with its
-- collection (a pack name or hash, 0 for the game's own clothes) and its
-- index inside it. Unlike the drawable number, they do not move when the
-- server adds clothing packs or loads them in another order.
---------------------------------------------------------------------------

local function lsmpFn(name)
  local ok, f = pcall(function() return lsmp[name] end)
  return ok and type(f) == "function" and f or nil
end
local function callFn(name, ...)
  local f = lsmpFn(name)
  if not f then return nil end
  local ok, r = pcall(f, ...)
  if ok and r ~= lsmp.null then return r end
  return nil
end

-- Where a drawable comes from: { c = collection, l = local index }, or nil.
-- kind: "component" (slots 0 to 11) or "prop" (anchors 0 to 11).
function ClientAPI.clothingRef(kind, slot, drawable, ped)
  slot, drawable = Util.toInt(slot), Util.toInt(drawable)
  if not slot or not drawable or drawable < 0 then return nil end
  ped = ped or playerPedId()
  local isProp = kind == "prop"
  local l = callFn(isProp and "getPedPropLocalIndex" or "getPedDrawableLocalIndex", ped, slot, drawable)
  if Util.toInt(l) == nil then return nil end
  local c = callFn(isProp and "getPedPropCollectionName" or "getPedDrawableCollectionName", ped, slot, drawable)
  if type(c) ~= "string" or c == "" then
    c = callFn(isProp and "getPedPropCollectionHash" or "getPedDrawableCollectionHash", ped, slot, drawable)
    if Util.toInt(c) == nil then return nil end
  end
  return { c = c, l = Util.toInt(l) }
end

-- The drawable to put on this ped for an entry { d, t, c, l }: the one of its
-- collection when the game knows it, otherwise d.
function ClientAPI.clothingDrawable(kind, slot, entry, ped)
  if type(entry) ~= "table" then return nil end
  local d = Util.toInt(entry.d)
  if entry.c == nil or Util.toInt(entry.l) == nil then return d end
  ped = ped or playerPedId()
  local isProp = kind == "prop"
  local g = callFn(isProp and "getPedPropGlobalIndex" or "getPedDrawableGlobalIndex", ped, Util.toInt(slot), entry.c, Util.toInt(entry.l))
  return Util.toInt(g) or d
end

-- Adds { c, l } to every piece of a skin or an outfit (components.cN, props.pN,
-- hair.style), from the drawables worn on this ped. A copy.
function ClientAPI.stampClothes(set, ped)
  if type(set) ~= "table" then return set end
  local out = Util.deepCopy(set)
  ped = ped or playerPedId()
  for _, part in ipairs({ { "components", "c", "component" }, { "props", "p", "prop" } }) do
    local t = out[part[1]]
    if type(t) == "table" then
      for key, x in pairs(t) do
        local slot = type(key) == "string" and Util.toInt(key:match("^" .. part[2] .. "(%d+)$"))
        if slot and type(x) == "table" then
          local ref = ClientAPI.clothingRef(part[3], slot, x.d, ped)
          x.c, x.l = ref and ref.c or nil, ref and ref.l or nil
        end
      end
    end
  end
  if type(out.hair) == "table" and Util.toInt(out.hair.style) then
    local ref = ClientAPI.clothingRef("component", 2, out.hair.style, ped)
    out.hair.c, out.hair.l = ref and ref.c or nil, ref and ref.l or nil
  end
  return out
end

-- { c = collection, l = local index } of a drawable on the local ped, or nil
-- (LS:MP without clothing collections). kind: "component" or "prop".
F.getClothingRef = function(_, kind, slot, drawable) return ClientAPI.clothingRef(kind, slot, drawable) end
-- The drawable to wear for { d, t, c, l } on the local ped: the one of its collection, otherwise d.
F.getClothingDrawable = function(_, kind, slot, entry) return ClientAPI.clothingDrawable(kind, slot, entry) end
-- A skin or an outfit with { c, l } added to every piece, read on the local ped: save it like this,
-- and it survives clothing packs added to the server later.
F.stampClothes = function(_, set) return ClientAPI.stampClothes(set) end

---------------------------------------------------------------------------
-- Living objects (server/objects.lua): their entity carries the object id,
-- its kind and its state. Read here; changed only by the server.
---------------------------------------------------------------------------

local function entityMeta(netId, key)
  local ok, v = pcall(lsmp.getEntityMeta, netId, key)
  if not ok or v == lsmp.null then return nil end
  return v
end

-- { id, type, state, netId } of the object an entity is, or nil.
F.getObjectFromEntity = function(_, netId)
  netId = Util.toInt(netId)
  local id = netId and entityMeta(netId, "rlx:obj")
  if not id then return nil end
  return { id = id, type = entityMeta(netId, "rlx:objType"), state = entityMeta(netId, "rlx:objState") or {}, netId = netId }
end

-- The server asks which of these objects this game did not build (a model
-- that cannot be created by the server): the answer goes back.
lsmp.onServer("rlx:objCheck", function(list)
  if type(list) ~= "table" then return end
  local missing = {}
  for i, netId in ipairs(list) do
    if i > 30 then break end
    local ok, h = pcall(lsmp.getEntityFromNetId, netId)
    if not ok or not h or h == 0 then missing[#missing + 1] = netId end
  end
  if #missing > 0 then lsmp.emitServer("rlx:objMissing", missing) end
end)

-- The state of an object near the player changed: local event
-- rlx:objectChanged (netId, id, type, state) for this client's scripts and pages.
lsmp.on("metaChange", function(_, netId, _, value)
  local id = entityMeta(netId, "rlx:obj")
  if id then lsmp.emit("rlx:objectChanged", netId, id, entityMeta(netId, "rlx:objType"), type(value) == "table" and value or {}) end
end, { scope = "entity", key = "rlx:objState" })

-- RLX.SetOutfit when the server could not dress the ped itself: lists of
-- { slot, d, t, c, l } (drawable -1 on a prop: no prop).
lsmp.onServer("rlx:outfit", function(o)
  if type(o) ~= "table" then return end
  local ped = playerPedId()
  for _, c in ipairs(o.components or {}) do
    local d = ClientAPI.clothingDrawable("component", c.slot, c, ped) or 0
    pcall(setPedComponentVariation, ped, c.slot, math.max(0, d), math.max(0, c.t or 0), 0)
  end
  for _, p in ipairs(o.props or {}) do
    local d = p.d < 0 and -1 or (ClientAPI.clothingDrawable("prop", p.slot, p, ped) or p.d)
    if d < 0 then pcall(clearPedProp, ped, p.slot) else pcall(setPedPropIndex, ped, p.slot, d, p.t or 0, true) end
  end
end)

---------------------------------------------------------------------------
-- Game texts: help (top left, with GTA's key icons:
-- "~INPUT_CONTEXT~ Open"), subtitle (bottom), placed 3D texts.
---------------------------------------------------------------------------

local function nat(name, ...)
  local args = table.pack(...)
  local ok, r = pcall(function() return _ENV[name](table.unpack(args, 1, args.n)) end)
  return ok, r
end

-- A framework text in the server's language (locales/).
F.translate = function(_, key, ...) return L(tostring(key), ...) end

-- RLX.ShowHelp("~INPUT_CONTEXT~ Open the trunk", 3000). An RLX key:
-- "{lock}" is replaced by the key the player uses for the action.
F.showHelp = function(_, text, ms)
  if type(text) ~= "string" then return false end
  text = text:gsub("{([%w_%-%.]+)}", function(action)
    if not Keys.actions[action] then return nil end
    return "[" .. (Keys.display(action) or "—") .. "]"
  end)
  local ok = nat("beginTextCommandDisplayHelp", "STRING")
  if not ok then return false end
  nat("addTextComponentSubstringPlayerName", text:sub(1, 99))
  nat("endTextCommandDisplayHelp", 0, false, false, Util.toInt(ms) or 4000)
  return true
end
F.hideHelp = function() nat("clearAllHelpMessages"); return true end

-- RLX.ShowSubtitle("Go to the marked point", 5000)
F.showSubtitle = function(_, text, ms)
  if type(text) ~= "string" then return false end
  local ok = nat("beginTextCommandPrint", "STRING")
  if not ok then return false end
  nat("addTextComponentSubstringPlayerName", text:sub(1, 99))
  nat("endTextCommandPrint", Util.toInt(ms) or 4000, true)
  return true
end

-- 3D texts placed once, drawn by the core while they exist:
-- RLX.Add3DText("panneau", { x, y, z }, "Garage", { distance = 15, scale = 0.4, color = { 255, 255, 255, 220 } })
Texts3D = {}
F.add3DText = function(from, id, coords, text, opts)
  local c = Util.vec(coords)
  if id == nil or not c or text == nil then return false end
  opts = type(opts) == "table" and opts or {}
  local col = type(opts.color) == "table" and opts.color or {}
  Texts3D[tostring(from) .. ":" .. tostring(id)] = { owner = from, coords = c, text = tostring(text):sub(1, 99),
    distance = Util.toNumber(opts.distance) or 15.0, scale = Util.toNumber(opts.scale) or 0.38,
    r = Util.toInt(col[1]) or 255, g = Util.toInt(col[2]) or 255, b = Util.toInt(col[3]) or 255, a = Util.toInt(col[4]) or 220 }
  return true
end
F.remove3DText = function(from, id) local k = tostring(from) .. ":" .. tostring(id); local had = Texts3D[k] ~= nil; Texts3D[k] = nil; return had end
lsmp.on("resourceStop", function(name) for k, t in pairs(Texts3D) do if t.owner == name then Texts3D[k] = nil end end end)
lsmp.onTick(function()
  if not next(Texts3D) then return end
  local me = getEntityCoords(playerPedId(), true)
  for _, t in pairs(Texts3D) do
    local dx, dy, dz = t.coords.x - me.x, t.coords.y - me.y, t.coords.z - me.z
    if dx * dx + dy * dy + dz * dz <= t.distance * t.distance then
      setDrawOrigin(t.coords.x, t.coords.y, t.coords.z, 0)
      setTextScale(t.scale, t.scale)
      setTextFont(4)
      setTextProportional(true)
      setTextColour(t.r, t.g, t.b, t.a)
      setTextCentre(true)
      setTextOutline()
      beginTextCommandDisplayText("STRING")
      addTextComponentSubstringPlayerName(t.text)
      endTextCommandDisplayText(0.0, 0.0, 0)
      clearDrawOrigin()
    end
  end
end)

-- Commands (client/commands.lua).
F.registerClientCommand = function(from, name, info) return Commands.registerClient(name, info, from) end
F.runCommand = function(_, line) return Commands.run(line) end
F.getCommands = function() return Commands.list() end

-- Asked by the server (RLX.OpenSkinMenu(source), RLX.OpenInventory(source)).
lsmp.onCall("rlx:skin:openFor", function(opts) return F.openSkinMenu(nil, opts) end)
lsmp.onServer("rlx:inventory:open", function() lsmp.emit("rlx:inventory:open") end)
-- The server dresses the player again (RLX.ApplySkin(source)): rlx_skin or your appearance resource handles it.
lsmp.onServer("rlx:applySkinNet", function(skin, sex) lsmp.emit("rlx:applySkin", skin, sex) end)

-- A stash opens (RLX.OpenStash, server or client side): the inventory
-- window shows it; without one, the player is told.
lsmp.onServer("rlx:stash:open", function(stash)
  Client.stash = stash
  if Client.provider("inventory") then
    lsmp.emit("rlx:inventory:openStash", stash)
  else
    Client.notify(L("stash_no_window"), "error")
    F.closeStash()
  end
end)
-- The server closed it (a bag emptied and gone): local event rlx:stashClosed (id).
lsmp.onServer("rlx:stash:close", function()
  local s = Client.stash
  Client.stash = nil
  if s then lsmp.emit("rlx:stashClosed", s.id) end
end)
lsmp.onServer("rlx:stash:update", function(stash)
  if Client.stash and stash and Client.stash.id == stash.id then
    Client.stash = stash
    lsmp.emit("rlx:stashChanged", stash)
  end
end)

---------------------------------------------------------------------------
-- Bridge
---------------------------------------------------------------------------

-- Names a function had before 0.28.0: still answered, and reported once per resource.
local ALIASES = { getPlayersInArea = "getPlayersInRadius" }
ClientAPI.ALIASES = ALIASES

local toldOld = {}
local function invoke(from, fn, args)
  if ALIASES[fn] then
    local key = tostring(from) .. ":" .. fn
    if not toldOld[key] then
      toldOld[key] = true
      lsmp.warn(("[RLX] %s calls %s, an old name: it still works, but use %s."):format(tostring(from), fn, ALIASES[fn]))
    end
    fn = ALIASES[fn]
  end
  local f = F[fn]
  if not f then return { ok = false, err = "unknown RLX function: " .. tostring(fn), code = "unknown_function" } end
  -- Its module is off (Config.Modules): nothing done, nil and the reason.
  local off = Modules.refuse(fn)
  if off then return { ok = true, r2 = off, code = "module_disabled" } end
  Errors.reset()
  local ok, a, b = pcall(f, from, Util.unpack(args))
  if not ok then
    lsmp.warn("[RLX] " .. tostring(from) .. " -> " .. fn .. ": " .. tostring(a))
    return { ok = false, err = tostring(a), code = "exception" }
  end
  local code = nil
  if (a == nil or a == false) and b ~= nil then code = Errors.codeOf(b) end
  return { ok = true, r1 = a, r2 = b, code = code }
end

lsmp.on("rlx:req", function(from, id, fn, args)
  if type(from) ~= "string" then return end
  local reply = invoke(from, fn, args)
  if not pcall(lsmp.emit, "rlx:res:" .. from, id, reply) then
    lsmp.emit("rlx:res:" .. from, id, { ok = false, err = "result cannot be sent (" .. tostring(fn) .. ")" })
  end
end)

lsmp.onCall("rlx:api", function(from, fn, args)
  return invoke(tostring(from or "?"), fn, args)
end)
