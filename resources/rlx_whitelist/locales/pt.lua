-- RLX Whitelist: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  on = "ligada", off = "desligada", state = "Whitelist {1}.", help = "Whitelist: status, on, off, add, addplayer, remove",
  no_capability = "{1}: falta ao recurso a capacidade players.whitelist (painel de administração)", exists = "já está na lista",
  not_found = "não está na lista", invalid = "número de conta LS:MP inválido (é o \"LS:MP ID\" do perfil no lsmp.gg, não o id do jogador em jogo: para um jogador conectado, use /whitelist addplayer <id>)",
  failed = "{1}: {2}", w_enable = "alterando", w_add = "adicionando", w_remove = "removendo",
  no_player = "Jogador não encontrado ou sem conta LS:MP.", added_player = "{1} ({2}) adicionado à whitelist.",
  usage = "Uso: /whitelist {1} <número da conta> | name <apelido> | ip <endereço>",
  looks_like_id = "\"{1}\" parece um id de jogador, não um número de conta LS:MP. Para um jogador conectado: /whitelist addplayer {1}",
  added = "Adicionado: {1} {2}", removed = "Removido: {1} {2}", actions = "Ações: status, on, off, add, addplayer, remove",
  log_added = "Adicionado à whitelist", log_removed = "Removido da whitelist",
}
