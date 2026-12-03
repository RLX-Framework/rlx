-- RLX (client): player settings and keys (shared/keys.lua).
--
-- Every RLX action (inventory, seatbelt, hands up...) has a default key.
-- Resources never read the keyboard: they use RLX.OnKey(action, onPress,
-- onRelease) / RLX.IsKeyDown(action), fed by the local event "rlx:key".
--   * Recent LS:MP clients (lsmp.keys): each action is an LS:MP key mapping
--     of the rlx resource. The player changes the keys in the GAME settings
--     (Esc > Settings > Key Bindings > the server's category), LS:MP keeps
--     the choice. RLX has no key page of its own any more.
--   * Older clients: RLX reads the game control of the default key every
--     frame (and a choice saved by an older RLX /keys page still applies).

if lsmp.gameType() ~= "MP" then return end

Client.settings = {}
Keys.actions = {}
local order = 0

-- An LS:MP key name or combination ("F5", "Ctrl+N", "Mouse4", "Num1").
local function isCombo(v) return type(v) == "string" and #v <= 32 and v:match("^[%w`;=,%-%./\\%[%]'+]+$") ~= nil end

-- { police = 2 } from "police", { "police", "ambulance" } or { police = 2 }.
local function jobMap(v)
  if type(v) == "string" then return { [v] = 0 } end
  if type(v) ~= "table" then return nil end
  local out = {}
  for k, g in pairs(v) do
    if type(k) == "string" then out[k] = Util.toInt(g) or 0 elseif type(g) == "string" then out[g] = 0 end
  end
  return next(out) and out or nil
end

-- def: name, label, default, group, and optionally job (+ onDuty) or permission:
-- the key exists only for those players (Esc > Settings > Key Bindings).
function Keys.addAction(def, from)
  if type(def) ~= "table" or type(def.name) ~= "string" or not def.name:match("^[%w_%-%.]+$") then return false, "invalid action" end
  local existing = Keys.actions[def.name]
  order = order + 1
  local default = def.default
  if not (Keys.byId[default] or isCombo(default)) then default = existing and existing.default or nil end
  Keys.actions[def.name] = {
    name = def.name, label = tostring(Util.tr(def.label) or def.name):sub(1, 64),
    default = default,
    group = tostring(Util.tr(def.group) or L("key_group_other")):sub(1, 32),
    order = existing and existing.order or order, resource = from,
    job = jobMap(def.job), onDuty = def.onDuty == true,
    permission = type(def.permission) == "string" and def.permission or nil,
  }
  lsmp.emit("rlx:keysChanged")
  return true
end

function Keys.removeAction(name)
  if not Keys.actions[name] then return false end
  Keys.actions[name] = nil
  lsmp.emit("rlx:keysChanged")
  return true
end

-- The place of a group in the settings (Config.KeyGroups), "Staff" last.
local function groupRank(group)
  for i, g in ipairs(Config.KeyGroups or {}) do
    if Util.tr(g) == group then return (Util.tr(g) == "Staff") and 1000 or i end
  end
  return 900
end

-- Permissions read from LS:MP, asked again now and then (they change while playing).
local permCache, permAt = {}, 0
local function hasPermission(perm)
  local now = lsmp.getTickCount()
  if now - permAt > 15000 then permCache, permAt = {}, now end
  if permCache[perm] == nil then
    local ok, yes = pcall(function() return lsmp.perms.has(perm) end)
    permCache[perm] = ok and yes == true
  end
  return permCache[perm]
end

-- Does this player get this key now (job, duty, permission)?
function Keys.visible(a)
  if a.permission and not hasPermission(a.permission) then return false end
  if a.job then
    local d = Client.data
    if not d then return false end
    local min = a.job[d.job.name]
    local gmin = d.gang and a.job[d.gang.name]
    local okJob = min ~= nil and d.job.grade >= min and (not a.onDuty or d.job.onDuty)
    local okGang = gmin ~= nil and (d.gang.grade or 0) >= gmin
    if not okJob and not okGang then return false end
  end
  return true
end

-- The label shown in the game settings: "Vehicle · Seatbelt".
function Keys.mappingLabel(a)
  if Config.KeyGroupPrefix == false then return a.label end
  return (a.group .. " · " .. a.label):sub(1, 64)
end

-- The actions, settings order: by group (Config.KeyGroups), then as declared.
function Keys.sorted()
  local list = {}
  for _, a in pairs(Keys.actions) do list[#list + 1] = a end
  table.sort(list, function(x, y)
    local gx, gy = groupRank(x.group), groupRank(y.group)
    if gx ~= gy then return gx < gy end
    return x.order < y.order
  end)
  return list
end

for _, a in ipairs(Config.Keys or {}) do Keys.addAction(a, "rlx") end

-- The account settings arrive on connection (before the character choice).
function Keys.loadSettings()
  local res = lsmp.callServer("rlx:settings")
  if res and res.ok and type(res.data) == "table" and type(res.data.settings) == "table" then
    Client.settings = res.data.settings
  end
  lsmp.emit("rlx:keysChanged")
end
lsmp.createThread(Keys.loadSettings)

lsmp.onServer("rlx:settingNet", function(key, value)
  Client.settings[key] = value
  lsmp.emit("rlx:settingChanged", key, value)
  if key == "keys" then lsmp.emit("rlx:keysChanged") end
end)

function Keys.setSetting(key, value)
  local res, err = lsmp.callServer("rlx:setSetting", key, value)
  if not res or not res.ok then return false, (res and res.err) or err end
  Client.settings[key] = value
  lsmp.emit("rlx:settingChanged", key, value)
  return true
end

---------------------------------------------------------------------------
-- Which key
---------------------------------------------------------------------------

Keys.down, Keys.mapped, Keys.pending = {}, {}, {}
Keys.native = (function() local ok, k = pcall(function() return lsmp.keys end); return ok and type(k) == "table" and type(k.register) == "function" end)()

-- RLX key id <-> LS:MP key name.
local NATIVE_NAMES = { LALT = "Alt", LCTRL = "Ctrl", CAPS = "CapsLock", BACKQUOTE = "`", COMMA = ",", PERIOD = ".",
  PAGEUP = "PageUp", PAGEDOWN = "PageDown", TAB = "Tab", INSERT = "Insert", DELETE = "Delete", HOME = "Home", END = "End" }
function Keys.nativeName(id)
  if id == nil then return nil end
  if NATIVE_NAMES[id] then return NATIVE_NAMES[id] end
  local n = type(id) == "string" and id:match("^NUM(%d)$")
  if n then return "Num" .. n end
  return id
end
local FROM_NATIVE = {}
for _, k in ipairs(Keys.KEYBOARD) do FROM_NATIVE[Keys.nativeName(k.id)] = k.id end

-- The default key of an action (an id of Keys.KEYBOARD, or an LS:MP combination).
-- Older clients: a choice saved by the old RLX key page wins.
function Keys.binding(name)
  if not Keys.native then
    local custom = type(Client.settings.keys) == "table" and Client.settings.keys[name]
    local k = custom and Keys.byId[custom]
    if k and not k.nativeOnly then return custom end
  end
  local a = Keys.actions[name]
  return a and a.default or nil
end

-- The key in effect, as LS:MP writes it ("F5", "Ctrl", "Ctrl+N"), the
-- player's choice in the game settings included. nil: no key.
function Keys.effective(name)
  local e = Keys.mapped[name]
  if e then
    local ok, k = pcall(function() return e.m:getKey() end)
    if ok then return k end
  end
  return Keys.nativeName(Keys.binding(name))
end

-- What the game writes on a key of Keys.KEYBOARD (it knows the player's layout).
function Keys.label(id)
  local k = Keys.byId[id]
  if not k then return id and tostring(id) or "—" end
  if not k.control then return k.label end
  local s = Client.buttonString and Client.buttonString(k.control)
  if type(s) == "string" and s:sub(1, 2) == "t_" and #s <= 6 then return s:sub(3) end
  return k.label
end

-- The key of an action, to show to the player ("F5", "Ctrl", "B").
function Keys.display(name)
  if Keys.native then return Keys.effective(name) end
  local id = Keys.binding(name)
  return id and Keys.label(id) or nil
end

-- The game control under the key of an action (nil if none): to turn off
-- the game's own action on it (crouch on Ctrl) or to show its icon.
-- Letters are matched by their place on a US keyboard.
function Keys.control(name)
  local id
  if Keys.native then id = FROM_NATIVE[Keys.effective(name) or ""] else id = Keys.binding(name) end
  local k = id and Keys.byId[id]
  return k and k.control or nil
end

-- The actions this player has, and their keys (settings order).
function Keys.list()
  local list, used = {}, {}
  local mine = {}
  for _, a in ipairs(Keys.sorted()) do if Keys.visible(a) then mine[#mine + 1] = a end end
  for _, a in ipairs(mine) do
    local key = Keys.display(a.name)
    if key then used[key] = (used[key] or 0) + 1 end
  end
  for i, a in ipairs(mine) do
    local key = Keys.display(a.name)
    local custom = false
    local e = Keys.mapped[a.name]
    if e then
      local ok, c = pcall(function() return e.m:isCustom() end)
      custom = ok and c == true
    end
    list[#list + 1] = {
      name = a.name, label = a.label, group = a.group, order = i,
      key = key, keyLabel = key or "—", default = Keys.nativeName(a.default), custom = custom,
      conflict = key ~= nil and (used[key] or 0) > 1,
      job = a.job and Util.deepCopy(a.job) or nil, permission = a.permission,
    }
  end
  return list
end

function Keys.justPressed(name)
  local c = Keys.control(name)
  return c ~= nil and (isControlJustPressed(0, c) or isDisabledControlJustPressed(0, c))
end

-- Kept for older callers (RLX.SetKey): the keys are chosen in the game settings now.
function Keys.set(name, id)
  if not Keys.actions[name] then return false, "unknown action" end
  if Keys.native then return false, E("keys_in_game") end
  if id ~= nil and (not Keys.byId[id] or Keys.byId[id].nativeOnly) then return false, E("key_unsupported") end
  local keys = {}
  for k, v in pairs(type(Client.settings.keys) == "table" and Client.settings.keys or {}) do keys[k] = v end
  keys[name] = id -- nil: default
  local ok, err = Keys.setSetting("keys", keys)
  if ok then lsmp.emit("rlx:keysChanged") end
  return ok, err
end

---------------------------------------------------------------------------
-- Press / release of every action: the local event "rlx:key" (name, down).
---------------------------------------------------------------------------

local function setDown(name, down)
  down = down == true
  if (Keys.down[name] == true) == down then return end
  Keys.down[name] = down or nil
  lsmp.emit("rlx:key", name, down)
end
Keys.setDown = setDown

-- Declares the LS:MP mapping of an action ONCE, with its default key. The
-- player's binding is LS:MP's business (game settings): never re-declared,
-- unless the label or the default changes (a resource restarted).
function Keys.mapAction(name)
  if not Keys.native then return true end
  local a = Keys.actions[name]
  -- Not for this player (job, permission): no mapping at all, so not in their settings.
  -- LS:MP keeps their binding for when it comes back.
  if a and not Keys.visible(a) then a = nil end
  local old = Keys.mapped[name]
  local key = a and Keys.nativeName(a.default) or nil
  local label = a and Keys.mappingLabel(a) or nil
  if old and a and old.key == key and old.label == label then return true end
  if old then
    pcall(function() old.m:destroy() end)
    Keys.mapped[name] = nil
    setDown(name, false)
  end
  if not a then Keys.pending[name] = nil; return true end
  local m, err = lsmp.keys.register(name, {
    label = label, key = key,
    onPress = function() setDown(name, true) end,
    onRelease = function() setDown(name, false) end,
  })
  if not m then
    err = err or lsmp.getLastError()
    if err == "unavailable" then Keys.pending[name] = true; return false end -- no world yet: later
    lsmp.warn("[RLX] key mapping " .. name .. " refused: " .. tostring(err))
    return false
  end
  Keys.pending[name] = nil
  Keys.mapped[name] = { m = m, key = key, label = label }
  return true
end

-- In the settings order (groups first), each action mapped or not for this player.
function Keys.mapAll()
  for _, a in ipairs(Keys.sorted()) do Keys.mapAction(a.name) end
  -- Actions removed by their resource.
  for name in pairs(Keys.mapped) do if not Keys.actions[name] then Keys.mapAction(name) end end
end

if Keys.native then
  lsmp.on("rlx:keysChanged", function() Keys.mapAll() end)
  -- A job, a grade, a duty, a character: the keys of this player change.
  for _, ev in ipairs({ "rlx:setJob", "rlx:setGang", "rlx:playerLoaded", "rlx:playerLogout" }) do
    lsmp.on(ev, function() Keys.mapAll() end)
  end
  -- Permissions (staff keys) given or taken while playing.
  lsmp.createThread(function()
    while true do
      lsmp.wait(20000)
      local any = false
      for _, a in pairs(Keys.actions) do if a.permission then any = true; break end end
      if any then Keys.mapAll() end
    end
  end)
  -- Mappings refused while the world was not there yet.
  lsmp.createThread(function()
    for _ = 1, 120 do
      lsmp.wait(1000)
      local any = false
      for name in pairs(Keys.pending) do any = true; Keys.mapAction(name) end
      if not any and next(Keys.mapped) then break end
      if not any then Keys.mapAll() end
    end
  end)
else
  -- Older clients: the game control of each action, every frame.
  lsmp.onTick(function()
    for name, a in pairs(Keys.actions) do
      local c = Keys.visible(a) and Keys.control(name) or nil
      if c then
        local held = isControlPressed(0, c) or isDisabledControlPressed(0, c)
        if isControlJustPressed(0, c) or isDisabledControlJustPressed(0, c) then
          if Keys.down[name] then setDown(name, false) end -- its release was missed
          setDown(name, true)
        elseif held ~= (Keys.down[name] == true) then
          setDown(name, held)
        end
      end
    end
  end)
end

---------------------------------------------------------------------------
-- RLX.OpenSettings(): the actions and their keys, and where to change them.
---------------------------------------------------------------------------

local shown = false
function Keys.openSettings()
  if shown then return false end
  local list = Keys.list()
  local where = Keys.native and L("keys_where") or L("keys_where_old")
  if not Client.provider("ui") then
    for _, a in ipairs(list) do lsmp.emit("chat:system", ("%s: %s"):format(a.label, a.keyLabel)) end
    lsmp.emit("chat:system", where)
    return true
  end
  shown = true
  local items, group = {}, nil
  for _, a in ipairs(list) do
    local right = a.keyLabel .. (a.custom and " *" or "")
    items[#items + 1] = {
      label = a.label, rightLabel = right, value = a.name,
      description = (a.group ~= group and a.group or nil),
    }
    group = a.group
  end
  local ok, err = pcall(UIK.menu, { title = L("keys_title"), subtitle = where, items = items })
  shown = false
  if not ok then lsmp.warn("[RLX] keys: " .. tostring(err)) end
  return true
end

-- No /keys command any more (the game settings show the keys): the list
-- stays reachable from a resource with RLX.OpenSettings() / RLX.GetKeyActions().
