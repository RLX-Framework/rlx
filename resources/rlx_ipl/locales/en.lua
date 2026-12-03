-- RLX IPL: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  perm = "Load or remove IPLs (/ipl)",
  help = "IPL: list [family] | on <id> | off <id> | group <family> on|off | set <id> <set> on|off | reset",
  listed = "{1} entry(ies): the list is in the F8 console and the server console.", loaded = "{1}: loaded", removed = "{1}: removed",
  group = "{1} entry(ies) of {2}: {3}", set = "set {1}: {2}", reset = "Back to the starting configuration.",
  unknown = "unknown: {1}", unknown_interior = "unknown interior: {1}", bad_set = "invalid set",
}
