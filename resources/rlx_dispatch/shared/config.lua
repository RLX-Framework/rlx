-- RLX Dispatch: settings (texts: locales/).
--
-- An alert goes to the players of a job who are on duty: a card slides in on
-- their screen (code, title, street, distance), a sound, a flashing blip with
-- a pulsing circle on the map for `duration` seconds, and the call in their F6
-- menu ("Calls"), where they take it (GPS, the caller is told), locate it or
-- close it. J: GPS to the last call.
--
-- Other server resources send alerts:
--   lsmp.call("rlx_dispatch:send", {
--     job = "police",                 -- or { "police", "ambulance" }
--     title = "Gunshots", text = "Grove Street",
--     coords = { x = ..., y = ..., z = ... },
--     code = "10-71",                 -- optional: shown on the card
--     icon = "shots",                 -- optional: police, ems, shots, alert (card icon)
--     caller = source,                -- optional: told when a unit takes the call
--     sprite = 110, color = 1,        -- optional blip
--     radius = 80.0,                  -- optional: an area instead of an exact spot
--     duration = 120,                 -- optional, seconds
--   })  -> alert id, number of units reached
--   lsmp.call("rlx_dispatch:list", "police") -> the alerts of a job
--   lsmp.call("rlx_dispatch:close", id)

DispatchConfig = {
  -- Jobs with a "Calls" entry in their F6 menu.
  jobs = { "police", "ambulance" },
  -- How long an alert stays (seconds), and how many at most per job.
  duration = 300,
  maxAlerts = 25,
  -- Blip of an alert (sprite, color, scale), unless the sender gives its own.
  -- It flashes for `flashSeconds`, inside a circle that pulses (`pulseRadius`
  -- meters around exact spots).
  blip = { sprite = 1, color = 1, scale = 1.0, flashSeconds = 12, pulseRadius = 45.0 },
  -- The card on screen: seconds it stays, how many at once, side.
  card = { seconds = 10, max = 3, side = "right" },
  -- Card colors per job (CSS colors).
  colors = { police = "#3d8bff", ambulance = "#ff5a5f", default = "#ffb020" },
  -- Commands for citizens: /<name> <message> calls a job.
  commands = {
    { name = "911", job = "police", code = "911", icon = "police", sprite = 480, color = 29 },
    { name = "ems", job = "ambulance", code = "EMS", icon = "ems", sprite = 153, color = 1 },
  },
  -- Seconds between two calls of the same player.
  cooldown = 30,
  -- Sound for the units when an alert arrives (game sounds), false: none.
  sound = { name = "Event_Message_Purple", set = "GTAO_FM_Events_Soundset" },
}
