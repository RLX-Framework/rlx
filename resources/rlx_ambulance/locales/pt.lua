-- RLX Ambulance: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  -- F6
  revive = "Reanimar", revive_desc = "RCP na pessoa inconsciente mais próxima.",
  heal_small = "Tratar um ferimento leve", heal_small_desc = "Uma atadura: recupera um pouco de vida.",
  heal_big = "Tratar um ferimento grave", heal_big_desc = "Um kit médico: vida completa.",
  diagnose = "Diagnosticar", diagnose_desc = "O estado da pessoa mais próxima.",
  put_in = "Colocar no veículo", put_in_desc = "A pessoa mais próxima, no veículo mais próximo.",
  take_out = "Tirar do veículo", take_out_desc = "A pessoa mais próxima sai.",
  not_dead = "Esta pessoa não está inconsciente.", is_dead = "Esta pessoa está inconsciente: reanime-a primeiro.",
  need_item = "Você precisa de: {1}.", reviving = "RCP...", healing = "Tratando...",
  revived = "{1} voltou.", reward = "Recompensa: {1} $.", healed_by = "Você foi atendido.", heal_done = "Tratamento feito.",
  diag_dead = "{1}: inconsciente há {2}.", diag_alive = "{1}: vida {2} %.", diag_min = "{1} min", diag_sec = "{1} s",
  no_vehicle = "Nenhum veículo por perto.", no_seat = "Nenhum lugar livre.", not_in_vehicle = "Esta pessoa não está em um veículo.",
  -- Socorro
  key_distress = "Pedir socorro (inconsciente)",
  hint_distress = "[{1}] Pedir socorro", hint_sent = "Socorro chamado: {1} {1|paramédico|paramédicos} em serviço.", hint_nobody = "Chamado enviado, mas nenhum paramédico está em serviço.",
  distress_title = "Pessoa inconsciente", distress_text = "{1} precisa de ajuda.", distress_wait = "O socorro já foi chamado: espere {1} s.",
  -- Locais
  cloakroom = "Vestiário", cloakroom_help = "[E] Vestiário",
  duty_on = "Entrar em serviço", duty_off = "Sair de serviço", now_on_duty = "Você está em serviço.", now_off_duty = "Você está fora de serviço.",
  uniform = "Uniforme de trabalho", civilian = "Roupa civil",
  pharmacy = "Farmácia", pharmacy_help = "[E] Farmácia", take_item = "Pegar", have = "você tem {1}/{2}", took = "Você pega {1} x{2}.", too_heavy = "Pesado demais.", full = "Você já tem o suficiente.",
  garage = "Veículos", garage_help = "[E] Veículos", store = "Guardar o veículo", spot_taken = "A vaga está ocupada.", spawned = "Veículo retirado: {1}.", stored = "Veículo guardado.", nothing_to_store = "Nenhum veículo de serviço por perto.", spawn_failed = "Não foi possível retirar o veículo: {1}",
  reception = "Recepção", reception_help = "[E] Ser atendido", reception_text = "Ser atendido por {1} $?", reception_ems = "Há um paramédico em serviço: /ems <mensagem>.", reception_progress = "Tratamento...", reception_done = "Você foi atendido.", no_money = "Dinheiro insuficiente.",
  off_duty = "Você não está em serviço.",
}

Labels = Labels or {}

Labels.pt = { ["Character"] = "Personagem", ["Lifeguard SUV"] = "SUV de salva-vidas", ["Hospital"] = "Hospital" }
