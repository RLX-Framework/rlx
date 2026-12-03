-- RLX HUD: settings.
-- (Which accounts go in the HUD: "hud" field of Config.Accounts in the
-- core. Which statuses have a gauge: "hud" field of Config.Status.)

HudConfig = {
  -- Cash and bank in the panel (the accounts marked hud = "wallet" / "bank" in the core).
  money = true,
  -- Status gauges (round, with an icon): health and armor, then the statuses
  -- marked hud = true in the core (hunger, thirst, stress...), then the voice.
  status = true,
  vitals = true,
  -- The job and gang, with their grade (and a green dot when on duty).
  job = true, gang = true,
  -- Where the panel goes: "minimap" (right of the minimap, it follows it),
  -- "bottom-right", "top-left".
  statusPosition = "minimap",
  -- In a vehicle: speedometer, fuel, seatbelt (rlx_vehicle, rlx_fuel). "kmh" or "mph".
  -- Only the driver sees it (passengers = true: passengers too). Hidden on foot and on death.
  vehicle = true, speedUnit = "kmh", passengers = false,
  -- Street, district and direction, above the minimap.
  street = true,
  -- The minimap (recent LS:MP clients; older ones keep the game's place):
  --   "edge": the bottom-left corner of the real screen on an ultrawide screen
  --           (GTA leaves it inside a centered 16:9 band); unchanged in 16:9
  --   "game": where GTA puts it
  --   { x = 0.01, y = 0.79, width = 0.11, height = 0.189 }: your own rectangle
  --           (screen fractions from the top left corner)
  minimap = "edge",
  -- Parts of GTA's own HUD hidden (recent LS:MP clients): our HUD already shows
  -- the street and the vehicle. Names: see "HUD components" in the LS:MP docs
  -- (wantedStars, weaponIcon, cash, vehicleName, areaName, streetName...).
  -- GTA's cash and bank are hidden: the panel shows them (HudConfig.money).
  hideGameHud = { "vehicleName", "areaName", "streetName", "cash", "mpCash", "cashChange", "mpTagCashFromBank" },
  -- Hide the recording indicator of the Rockstar Editor (LS:MP keeps the editor
  -- itself: resources cannot turn it off).
  hideReplay = true,
  -- Voice range and microphone (rlx_voice).
  voice = true,
  -- GTA's own weapon counter already shows "magazine / spare rounds" (the ammo
  -- items). true: our own counter top right instead (it hides GTA's).
  ammo = false,
  -- Player IDs above heads while holding a key (action "ids" of the RLX keys).
  -- Restricted to those with the permission (staff: the admin group has everything); permission = nil: everyone.
  ids = { enabled = true, distance = 25.0, permission = "rlx.hud.ids" },
}

