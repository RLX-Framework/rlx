-- RLX Basics: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  eating = "Você come.", drinking = "Você bebe.", bandage_progress = "Curativo...", bandage_done = "Curativo feito.",
  repair_progress = "Consertando...", repaired = "Veículo consertado.", no_vehicle_near = "Nenhum veículo para consertar por perto.",
  card_title = "RG · San Andreas", card_born = "Nascido em", card_sex = "Sexo", card_female = "Feminino", card_male = "Masculino",
  card_height = "Altura", card_citizen = "Cidadão n.º", card_shown = "Você mostra seu RG.",
  shop = "Máquina de venda", shop_help = "[E] Máquina de venda", shop_cash = "Dinheiro: {1} $", how_many = "Quantos?", quantity = "Quantidade",
  too_heavy = "Você não consegue carregar tudo isso.", no_money = "Dinheiro insuficiente.", bought = "Comprado: {1} × {2} por {3} $",
  pay_help = "Dar dinheiro a um jogador próximo", bad_player = "Jogador inválido.", bad_amount = "Quantia inválida.",
  too_far = "Este jogador está longe demais.", paid = "Você deu {1} $ para {2}.", got_paid = "{1} te deu {2} $.",
  repair = "Consertar o veículo", repair_desc = "O veículo mais próximo.",
  impound = "Rebocar", impound_desc = "O veículo (vazio) mais próximo.", occupied = "Tem alguém neste veículo.",
  impounding = "Rebocando...", impounded = "Veículo enviado para o pátio.", impound_failed = "Este veículo não pode ser movido.",
  screendemo_help = "Tela de exemplo: na parede para onde você olha (off: remover)", screendemo_on = "Tela colocada (mantida após reiniciar).", screendemo_off = "Tela removida.", screendemo_nowall = "Olhe para uma parede a menos de 25 m.",
  guidedemo_help = "NPC de exemplo para conversar, na sua frente (off: remover)", guidedemo_on = "O guia está aqui (mantido após reiniciar). Mire nele (Alt) > Conversar.", guidedemo_off = "Guia removido.", guidedemo_nowhere = "Você não está em jogo.",
  guide_name = "Guia", guide_talk = "Conversar", guide_hello = "E aí! Estou aqui para te mostrar o que o RLX faz. O que você quer?",
  guide_race = "Uma corrida a pé!", guide_tour = "Me mostre a área (câmera)", guide_notes_opt = "Fazer anotações comigo", guide_bye = "Nada, tchau",
  guide_go = "JÁ", guide_race_done = "CONCLUÍDO", guide_race_failed = "Corrida perdida ({1}).",
  guide_tour_done = "Bela vista, né?", guide_tour_skipped = "Passeio pulado.",
  guide_gift_opt = "Você tem algo para mim?", guide_gift_text = "O guia te dá 6 sucatas e 3 fitas adesivas, para fabricar na bancada dele.",
  guide_gift_yes = "Recebido! Mire na bancada (Alt) > Fabricar.", guide_gift_no = "Presente recusado.", guide_gift_late = "Sem resposta.",
  plant_label = "Pé de cânhamo", plant_water = "Regar", plant_harvest = "Colher", plant_dig = "Arrancar",
  guide_bench = "Bancada do guia", guide_craft = "Fabricar", guide_tools = "Ferramentas",
  guide_notes = "Fazendo anotações", guide_notes_done = "Anotações feitas.", guide_notes_cancelled = "Cancelado.",
  hall_title = "Prefeitura", hall_subtitle = "Perdeu seus documentos? Tire novos aqui.", hall_open = "[E] Prefeitura",
  hall_id = "Novo RG", hall_license = "Nova carteira: {1}", hall_papers = "Documento do veículo · {1}",
  hall_done = "Aqui estão seus documentos.", hall_failed = "Não é possível.", vest_putting = "Vestindo o colete",
}

Labels = Labels or {}

Labels.pt = {
  ["Hemp seed"] = "Semente de cânhamo", ["Hemp"] = "Cânhamo", ["Scrap metal"] = "Sucata", ["Duct tape"] = "Fita adesiva", ["Sandwich"] = "Sanduíche", ["Burger"] = "Hambúrguer",
  ["Chocolate bar"] = "Barra de chocolate", ["Cola"] = "Refrigerante de cola", ["Coffee"] = "Café", ["Orange juice"] = "Suco de laranja",
  ["City hall"] = "Prefeitura", ["Taxi"] = "Táxi",
}
