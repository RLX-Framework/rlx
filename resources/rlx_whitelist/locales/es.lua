-- RLX Whitelist: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  on = "activada", off = "desactivada", state = "Lista blanca {1}.", help = "Lista blanca: status, on, off, add, addplayer, remove",
  no_capability = "{1}: al recurso le falta la capacidad players.whitelist (panel de administración)", exists = "ya está en la lista",
  not_found = "no está en la lista", invalid = "número de cuenta LS:MP no válido (es el \"LS:MP ID\" del perfil de lsmp.gg, no el id del jugador en juego: para un jugador conectado, usa /whitelist addplayer <id>)",
  failed = "{1}: {2}", w_enable = "cambiando", w_add = "añadiendo", w_remove = "quitando",
  no_player = "Jugador no encontrado o sin cuenta LS:MP.", added_player = "{1} ({2}) añadido a la lista blanca.",
  usage = "Uso: /whitelist {1} <número de cuenta> | name <apodo> | ip <dirección>",
  looks_like_id = "\"{1}\" parece un id de jugador, no un número de cuenta LS:MP. Para un jugador conectado: /whitelist addplayer {1}",
  added = "Añadido: {1} {2}", removed = "Quitado: {1} {2}", actions = "Acciones: status, on, off, add, addplayer, remove",
  log_added = "Añadido a la lista blanca", log_removed = "Quitado de la lista blanca",
}
