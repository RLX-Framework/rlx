-- RLX: keys. Each RLX action has a default key. On a recent LS:MP client
-- every action is an LS:MP key mapping (lsmp.keys, see client/keys.lua):
-- the player changes the keys in the game settings (Esc > Settings > Key
-- Bindings). On an older client RLX
-- reads the game "control" of the default key.
--
-- KEYBOARD: the known keys. code = the physical key (KeyboardEvent.code),
-- control = the game control on that key (GTA's default keyboard, US
-- places), nativeOnly = no game control behind it (LS:MP key mappings only).
-- A default can also be any LS:MP key name or combination ("Ctrl+N",
-- "Mouse4"). LS:MP letters are the letters PRINTED on the player's keyboard:
-- avoid Z, Q, W, A (movement on AZERTY or QWERTY) and the keys GTA uses.

Keys = {}

Keys.KEYBOARD = {
  { id = "F5", code = "F5", control = 166, label = "F5" },
  { id = "F6", code = "F6", control = 167, label = "F6" },
  { id = "F7", code = "F7", control = 168, label = "F7" },
  { id = "F9", code = "F9", control = 56, label = "F9" },
  { id = "F10", code = "F10", control = 57, label = "F10" },
  { id = "B", code = "KeyB", control = 29, label = "B" },
  { id = "G", code = "KeyG", control = 47, label = "G" },
  { id = "H", code = "KeyH", control = 74, label = "H" },
  { id = "L", code = "KeyL", control = 182, label = "L" },
  { id = "M", code = "KeyM", control = 244, label = "M" },
  { id = "X", code = "KeyX", control = 73, label = "X" },
  { id = "Y", code = "KeyY", control = 246, label = "Y" },
  { id = "N", code = "KeyN", control = 249, label = "N" },
  { id = "TAB", code = "Tab", control = 37, label = "Tab" },
  { id = "Z", code = "KeyZ", control = 20, label = "Z" },
  { id = "CAPS", code = "CapsLock", control = 171, label = "Caps" },
  { id = "LALT", code = "AltLeft", control = 19, label = "Alt" },
  { id = "LCTRL", code = "ControlLeft", control = 36, label = "Ctrl" },
  { id = "HOME", code = "Home", control = 213, label = "Home" },
  { id = "PAGEUP", code = "PageUp", control = 10, label = "PgUp" },
  { id = "PAGEDOWN", code = "PageDown", control = 11, label = "PgDn" },
  { id = "INSERT", code = "Insert", control = 121, label = "Ins" },
  { id = "DELETE", code = "Delete", control = 178, label = "Del" },
  { id = "BACKQUOTE", code = "Backquote", control = 243, label = "²" },
  { id = "COMMA", code = "Comma", control = 82, label = "," },
  { id = "PERIOD", code = "Period", control = 81, label = "." },
  { id = "1", code = "Digit1", control = 157, label = "1" },
  { id = "2", code = "Digit2", control = 158, label = "2" },
  { id = "3", code = "Digit3", control = 160, label = "3" },
  { id = "4", code = "Digit4", control = 164, label = "4" },
  { id = "5", code = "Digit5", control = 165, label = "5" },
  { id = "6", code = "Digit6", control = 159, label = "6" },
  { id = "7", code = "Digit7", control = 161, label = "7" },
  { id = "8", code = "Digit8", control = 162, label = "8" },
  { id = "9", code = "Digit9", control = 163, label = "9" },
  -- Only with LS:MP key mappings (recent clients): no game control behind them.
  -- (F1 opens the LS:MP menu: left out.)
  { id = "F2", code = "F2", label = "F2", nativeOnly = true },
  { id = "F3", code = "F3", label = "F3", nativeOnly = true },
  { id = "F4", code = "F4", label = "F4", nativeOnly = true },
  { id = "F11", code = "F11", label = "F11", nativeOnly = true },
  { id = "F12", code = "F12", label = "F12", nativeOnly = true },
  { id = "END", code = "End", label = "End", nativeOnly = true },
  { id = "NUM0", code = "Numpad0", label = "Num 0", nativeOnly = true },
  { id = "NUM1", code = "Numpad1", label = "Num 1", nativeOnly = true },
  { id = "NUM2", code = "Numpad2", label = "Num 2", nativeOnly = true },
  { id = "NUM3", code = "Numpad3", label = "Num 3", nativeOnly = true },
  { id = "NUM4", code = "Numpad4", label = "Num 4", nativeOnly = true },
  { id = "NUM5", code = "Numpad5", label = "Num 5", nativeOnly = true },
  { id = "NUM6", code = "Numpad6", label = "Num 6", nativeOnly = true },
  { id = "NUM7", code = "Numpad7", label = "Num 7", nativeOnly = true },
  { id = "NUM8", code = "Numpad8", label = "Num 8", nativeOnly = true },
  { id = "NUM9", code = "Numpad9", label = "Num 9", nativeOnly = true },
}

-- Game control index -> INPUT_ name. In GTA text, "~INPUT_PICKUP~" is drawn
-- by the game as the key icon of the player's own keyboard (help text,
-- notifications, subtitles): Keys.token(38) = "~INPUT_PICKUP~".
Keys.INPUT = {
  [1] = "INPUT_LOOK_LR", [10] = "INPUT_SCRIPTED_FLY_ZUP", [11] = "INPUT_SCRIPTED_FLY_ZDOWN", [14] = "INPUT_WEAPON_WHEEL_NEXT",
  [15] = "INPUT_WEAPON_WHEEL_PREV", [19] = "INPUT_CHARACTER_WHEEL", [20] = "INPUT_MULTIPLAYER_INFO", [21] = "INPUT_SPRINT",
  [22] = "INPUT_JUMP", [23] = "INPUT_ENTER", [24] = "INPUT_ATTACK", [25] = "INPUT_AIM", [29] = "INPUT_SPECIAL_ABILITY_SECONDARY",
  [32] = "INPUT_MOVE_UP_ONLY", [33] = "INPUT_MOVE_DOWN_ONLY", [34] = "INPUT_MOVE_LEFT_ONLY", [35] = "INPUT_MOVE_RIGHT_ONLY",
  [36] = "INPUT_DUCK", [37] = "INPUT_SELECT_WEAPON", [38] = "INPUT_PICKUP", [44] = "INPUT_COVER", [47] = "INPUT_DETONATE",
  [51] = "INPUT_CONTEXT", [56] = "INPUT_DROP_WEAPON", [57] = "INPUT_DROP_AMMO", [73] = "INPUT_VEH_DUCK", [74] = "INPUT_VEH_HEADLIGHT",
  [75] = "INPUT_VEH_EXIT", [81] = "INPUT_VEH_NEXT_RADIO", [82] = "INPUT_VEH_PREV_RADIO", [121] = "INPUT_VEH_FLY_ATTACK_CAMERA",
  [157] = "INPUT_SELECT_WEAPON_UNARMED", [158] = "INPUT_SELECT_WEAPON_MELEE", [159] = "INPUT_SELECT_WEAPON_HANDGUN",
  [160] = "INPUT_SELECT_WEAPON_SHOTGUN", [161] = "INPUT_SELECT_WEAPON_SMG", [162] = "INPUT_SELECT_WEAPON_AUTO_RIFLE",
  [163] = "INPUT_SELECT_WEAPON_SNIPER", [164] = "INPUT_SELECT_WEAPON_HEAVY", [165] = "INPUT_SELECT_WEAPON_SPECIAL",
  [166] = "INPUT_SELECT_CHARACTER_MICHAEL", [167] = "INPUT_SELECT_CHARACTER_FRANKLIN", [168] = "INPUT_SELECT_CHARACTER_TREVOR",
  [171] = "INPUT_SPECIAL_ABILITY_PC", [172] = "INPUT_CELLPHONE_UP", [173] = "INPUT_CELLPHONE_DOWN", [176] = "INPUT_CELLPHONE_SELECT",
  [177] = "INPUT_CELLPHONE_CANCEL", [178] = "INPUT_CELLPHONE_OPTION", [182] = "INPUT_CELLPHONE_CAMERA_FOCUS_LOCK",
  [191] = "INPUT_FRONTEND_RDOWN", [200] = "INPUT_FRONTEND_PAUSE_ALTERNATE", [213] = "INPUT_FRONTEND_SOCIAL_CLUB_SECONDARY",
  [241] = "INPUT_CURSOR_SCROLL_UP", [242] = "INPUT_CURSOR_SCROLL_DOWN", [243] = "INPUT_ENTER_CHEAT_CODE",
  [244] = "INPUT_INTERACTION_MENU", [246] = "INPUT_MP_TEXT_CHAT_TEAM",
}
function Keys.token(control)
  local name = Keys.INPUT[math.tointeger(control) or -1]
  return name and ("~" .. name .. "~") or nil
end

Keys.byId, Keys.byCode = {}, {}
for _, k in ipairs(Keys.KEYBOARD) do Keys.byId[k.id] = k; Keys.byCode[k.code] = k end

-- The actions of RLX and its resources (a resource can add some:
-- client-side RLX.RegisterKeyAction). default = an id of KEYBOARD or an
-- LS:MP key name. The player's own keys live in the game settings.
Config.Keys = {
  { name = "inventory", label = { en = "Inventory", fr = "Inventaire" }, default = (Config.Weapons and Config.Weapons.mode == "items") and "TAB" or "F5", group = { en = "General", fr = "Général" } },
  { name = "jobmenu", label = { en = "Job menu", fr = "Menu métier" }, default = "F6", group = { en = "General", fr = "Général" } },
  { name = "target", label = { en = "Targeting (hold)", fr = "Ciblage (maintenir)" }, default = "LALT", group = { en = "General", fr = "Général" } },
  { name = "requestAccept", label = { en = "Accept a request", fr = "Accepter une demande" }, default = "Y", group = { en = "General", fr = "Général" } },
  { name = "requestDeny", label = { en = "Refuse a request", fr = "Refuser une demande" }, default = "N", group = { en = "General", fr = "Général" } },
  { name = "hotbar1", label = { en = "Inventory slot 1", fr = "Emplacement 1 de l'inventaire" }, default = "1", group = { en = "Inventory", fr = "Inventaire" } },
  { name = "hotbar2", label = { en = "Inventory slot 2", fr = "Emplacement 2 de l'inventaire" }, default = "2", group = { en = "Inventory", fr = "Inventaire" } },
  { name = "hotbar3", label = { en = "Inventory slot 3", fr = "Emplacement 3 de l'inventaire" }, default = "3", group = { en = "Inventory", fr = "Inventaire" } },
  { name = "hotbar4", label = { en = "Inventory slot 4", fr = "Emplacement 4 de l'inventaire" }, default = "4", group = { en = "Inventory", fr = "Inventaire" } },
  { name = "hotbar5", label = { en = "Inventory slot 5", fr = "Emplacement 5 de l'inventaire" }, default = "5", group = { en = "Inventory", fr = "Inventaire" } },
  { name = "handsup", label = { en = "Hands up", fr = "Mains en l'air" }, default = "X", group = { en = "Character", fr = "Personnage" } },
  { name = "crouch", label = { en = "Crouch", fr = "S'accroupir" }, default = "LCTRL", group = { en = "Character", fr = "Personnage" } },
  { name = "ragdoll", label = { en = "Ragdoll (fall / get up)", fr = "Ragdoll (tomber / se relever)" }, default = "G", group = { en = "Character", fr = "Personnage" } },
  { name = "vehmenu", label = { en = "Vehicle menu", fr = "Menu du véhicule" }, default = "F7", group = { en = "Vehicle", fr = "Véhicule" } },
  { name = "seatbelt", label = { en = "Seatbelt", fr = "Ceinture" }, default = "B", group = { en = "Vehicle", fr = "Véhicule" } },
  { name = "lock", label = { en = "Lock the vehicle", fr = "Verrouiller le véhicule" }, default = "L", group = { en = "Vehicle", fr = "Véhicule" } },
  { name = "voiceRange", label = { en = "Voice range", fr = "Portée de la voix" }, default = "F11", group = { en = "Voice", fr = "Voix" } },
  { name = "radio", label = { en = "Talk on the radio (hold)", fr = "Parler à la radio (maintenir)" }, default = "CAPS", group = { en = "Voice", fr = "Voix" } },
  { name = "ids", label = { en = "Player IDs (hold)", fr = "Numéros des joueurs (maintenir)" }, default = "HOME", group = "Staff", permission = "rlx.hud.ids" },
}

-- The order of the groups in the game settings (Esc > Settings > Key Bindings):
-- LS:MP shows one category per server, so each key reads "Group · Action" and
-- the groups follow this order. A group not listed comes before "Staff".
-- An action can be kept for a job ({ job = "police" }, { job = { police = 2 }, onDuty = true })
-- or a permission ({ permission = "rlx.admin" }): the others do not see it at all.
Config.KeyGroups = {
  { en = "General", fr = "Général" }, { en = "Inventory", fr = "Inventaire" }, { en = "Character", fr = "Personnage" },
  { en = "Vehicle", fr = "Véhicule" }, { en = "Voice", fr = "Voix" }, { en = "Jobs", fr = "Métiers" },
  { en = "Police", fr = "Police" }, { en = "EMS", fr = "EMS" }, "Staff",
}
-- false: the labels without the group in front.
Config.KeyGroupPrefix = true
