-- RLX Doorlock: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  lock = "Trancar a porta", unlock = "Destrancar a porta", locked = "Porta trancada.", unlocked = "Porta destrancada.",
  state_locked = "~r~Trancada", state_open = "~g~Aberta", no_key = "Você não tem a chave desta porta.",
  lockpicking = "Arrombando a fechadura...", picked = "Fechadura arrombada.", pick_failed = "Falhou.", pick_broke = "A gazua quebrou.", not_locked = "Esta porta não está trancada.",
  target_pick = "Arrombar a fechadura", perm = "Criar e remover portas com tranca",
  create_help = "Criar uma porta com tranca (mire nela)", remove_help = "Remover a porta com tranca mais próxima", list_help = "Lista das portas com tranca",
  aim = "Mire em uma porta (duas para portas duplas).", hint_pick = "Escolher a porta", hint_done = "Concluir", hint_cancel = "Cancelar",
  not_door = "Isso não é uma porta (nenhum objeto mirado).", picked_door = "Porta {1} escolhida.", cancelled = "Criação cancelada.",
  form_title = "Nova porta", form_label = "Nome", form_job = "Empregos ou gangues (separados por vírgula)", form_item = "Item que abre (opcional)",
  form_locked = "Ao iniciar", opt_locked = "Trancada", opt_open = "Aberta", form_autolock = "Tranca sozinha de novo (segundos, 0: não)",
  created = "Porta \"{1}\" criada.", removed = "Porta \"{1}\" removida.", none_near = "Nenhuma porta criada em jogo a menos de 3 m.",
  config_door = "Esta porta vem da config: remova-a de shared/config.lua.", list = "{1} {1|porta|portas}: {2}", refused = "Recusado: {1}",
}

Labels = Labels or {}

Labels.pt = {
  ["Mission Row PD: entrance"] = "DP Mission Row: entrada", ["Mission Row PD: locker room"] = "DP Mission Row: vestiário",
  ["Mission Row PD: captain's office"] = "DP Mission Row: sala do capitão", ["Mission Row PD: armory"] = "DP Mission Row: arsenal",
  ["Mission Row PD: stairs to the cells"] = "DP Mission Row: escada para as celas", ["Mission Row PD: cells"] = "DP Mission Row: celas",
  ["Cell 1"] = "Cela 1", ["Cell 2"] = "Cela 2", ["Cell 3"] = "Cela 3", ["Mission Row PD: roof"] = "DP Mission Row: telhado",
}
