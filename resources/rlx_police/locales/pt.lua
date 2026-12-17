-- RLX Police: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  -- F6
  cuff = "Algemar / desalgemar", cuff_desc = "A pessoa mais próxima.",
  escort = "Escoltar", escort_desc = "Segurar a pessoa algemada mais próxima (de novo: soltar).",
  put_in = "Colocar no veículo", put_in_desc = "A pessoa mais próxima, no banco de trás do veículo mais próximo.",
  take_out = "Tirar do veículo", take_out_desc = "A pessoa mais próxima sai.",
  search = "Revistar", search_desc = "Revistar os bolsos da pessoa mais próxima e apreender.",
  fine = "Multa", fine_desc = "Uma multa para a pessoa mais próxima.",
  jail = "Mandar para a prisão", jail_desc = "Penitenciária de Bolingbroke.",
  idcard = "Verificar identidade", idcard_desc = "O RG da pessoa mais próxima.",
  licenses = "Licenças", licenses_desc = "Ver e cassar as licenças da pessoa mais próxima.",
  vehinfo = "Info do veículo", vehinfo_desc = "Placa, modelo e dono do veículo mais próximo.",
  unlock = "Destrancar o veículo", unlock_desc = "Forçar a fechadura do veículo mais próximo.",
  objects = "Objetos de via", objects_desc = "Colocar cones e barreiras, ou recolher um.",
  -- Algemas, escolta, veículo
  now_cuffed = "{1} está algemado.", now_free = "{1} foi desalgemado.", you_cuffed = "Você está algemado.", you_uncuffed = "Você foi desalgemado.",
  not_cuffed = "Esta pessoa não está algemada.", escort_on = "Você escolta {1}.", escort_off = "Você soltou {1}.",
  no_vehicle = "Nenhum veículo por perto.", no_seat = "Nenhum lugar livre.", not_in_vehicle = "Esta pessoa não está em um veículo.",
  -- Revista
  search_ask = "{1} quer te revistar.", search_refused = "A pessoa recusa.", search_title = "Revista: {1}",
  search_empty = "Nada para apreender.", seize = "Apreender", seize_count = "Quantos?", seized = "Apreendido: {1} x{2}.", seized_target = "Um policial apreendeu: {1} x{2}.",
  weapon = "Arma", ammo = "{1} {1|bala|balas}", cash = "Dinheiro", dirty = "Dinheiro sujo", too_heavy = "Pesado demais para você.",
  -- Multa
  fine_title = "Multa: {1}", fine_custom = "Outro valor", fine_amount = "Valor", fine_reason = "Motivo",
  fine_sent = "Multa de {1} $ por {2}.", fine_paid = "Você foi multado em {1} $ ({2}).", fine_no_money = "Dinheiro insuficiente no banco: a multa não foi paga.",
  -- Prisão
  jail_minutes = "Minutos", jail_reason = "Motivo", jail_grade = "Seu cargo é baixo demais.",
  jailed = "{1} vai para a prisão por {2} min.", you_jailed = "Prisão: {1} min ({2}).", jail_left = "Prisão: {1}", released = "Você está livre.",
  jail_back = "Você não pode sair da prisão.", not_jailed = "Esta pessoa não está presa.", unjail_done = "{1} foi solto.",
  unjail_help = "Soltar um preso", jail_help = "Mandar um jogador para a prisão",
  -- Identidade, licenças, veículos
  card_title = "RG", card_born = "Nascimento", card_citizen = "Cidadão n.º", card_job = "Emprego",
  no_licenses = "Nenhuma licença.", license_revoke = "Cassar: {1}?", license_revoked = "Licença cassada: {1}.", license_revoked_target = "Um policial cassou sua licença: {1}.",
  veh_info = "Placa {1} — {2} — dono: {3}.", veh_unknown = "desconhecido", veh_none = "ninguém (sem registro)",
  unlocking = "Forçando a fechadura...", unlocked = "Veículo destrancado.",
  -- Objetos
  place = "Colocar: {1}", remove_obj = "Recolher o objeto mais próximo", placed = "Objeto colocado.", removed = "Objeto recolhido.", no_object = "Nenhum objeto da polícia por perto.", too_many = "Você colocou objetos demais ({1}).", too_far = "Longe demais.",
  -- Locais
  cloakroom = "Vestiário", cloakroom_help = "[E] Vestiário",
  duty_on = "Entrar em serviço", duty_off = "Sair de serviço", now_on_duty = "Você está em serviço.", now_off_duty = "Você está fora de serviço.",
  uniform = "Farda de trabalho", civilian = "Roupa civil",
  armory = "Arsenal", armory_help = "[E] Arsenal", take = "Pegar", give_back = "Devolver todas as armas de serviço", vest = "Colete à prova de balas", stash = "Depósito da delegacia",
  weapon_taken = "Arma retirada.", weapons_back = "Armas de serviço devolvidas.", vest_on = "Colete vestido.",
  need_cuffs = "Você precisa de algemas (arsenal).", equipment_taken = "Retirado: está no seu inventário.", badge = "Seu distintivo", badge_taken = "Seu distintivo está no seu inventário.",
  garage = "Veículos", garage_help = "[E] Veículos", store = "Guardar o veículo", spot_taken = "A vaga está ocupada.", spawned = "Veículo retirado: {1}.", stored = "Veículo guardado.", nothing_to_store = "Nenhum veículo de serviço por perto.", spawn_failed = "Não foi possível retirar o veículo: {1}",
  off_duty = "Você não está em serviço.",
  -- Tiros
  shots_title = "Tiros", shots_text = "Tiros ouvidos por aqui.",
}

-- Os nomes da config, pelo nome em inglês.
Labels = Labels or {}

Labels.pt = {
  ["Speeding"] = "Excesso de velocidade", ["Running a red light"] = "Avançar o sinal vermelho", ["Dangerous driving"] = "Direção perigosa",
  ["Driving without a license"] = "Dirigir sem carteira", ["Insult to an officer"] = "Desacato", ["Carrying a weapon without a license"] = "Porte ilegal de arma",
  ["Cone"] = "Cone", ["Barrier"] = "Barreira", ["Police barrier"] = "Barreira policial", ["Road works sign"] = "Placa de obras",
  ["Nightstick"] = "Cassetete", ["Flashlight"] = "Lanterna", ["Taser"] = "Taser", ["Combat pistol"] = "Pistola de combate", ["Pump shotgun"] = "Escopeta pump",
  ["Carbine rifle"] = "Carabina", ["Cruiser"] = "Viatura", ["Buffalo"] = "Buffalo", ["Interceptor"] = "Interceptor", ["Motorbike"] = "Moto",
  ["Transport van"] = "Camburão", ["Police station"] = "Delegacia",
}
