-- RLX Voice: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  whisper = "Whisper", normal = "Normal", shout = "Shout",
  range_set = "Voice: {1} ({2} m).",
  proximity_off = "Proximity voice is off on this server: LS:MP keeps it for servers whose owner has a Patreon plan. Your range is saved anyway.",
  radio_joined = "Radio: frequency {1}.", radio_left = "Radio off.", radio_need_item = "You need a radio.",
  radio_restricted = "Restricted frequency.", radio_bad = "Frequency between {1} and {2}.", radio_usage = "/radio <frequency> or /radio off", radio_help = "Join a radio frequency (off: leave)", freq_field = "Frequency (0 = off)",
}
