-- RLX Whitelist: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  on = "on", off = "off", state = "Whitelist {1}.", help = "Whitelist: status, on, off, add, addplayer, remove",
  no_capability = "{1}: the resource lacks the players.whitelist capability (admin panel)", exists = "already in the list",
  not_found = "not in the list", invalid = "invalid LS:MP account number (it is the \"LS:MP ID\" of the lsmp.gg profile, not the in-game player id: for a connected player, use /whitelist addplayer <id>)",
  failed = "{1}: {2}", w_enable = "switching", w_add = "adding", w_remove = "removing",
  no_player = "Player not found or without an LS:MP account.", added_player = "{1} ({2}) added to the whitelist.",
  usage = "Usage: /whitelist {1} <account number> | name <nickname> | ip <address>",
  looks_like_id = "\"{1}\" looks like a player id, not an LS:MP account number. For a connected player: /whitelist addplayer {1}",
  added = "Added: {1} {2}", removed = "Removed: {1} {2}", actions = "Actions: status, on, off, add, addplayer, remove",
  log_added = "Added to the whitelist", log_removed = "Removed from the whitelist",
}
