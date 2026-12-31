-- RLX Properties: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  door = "[E] {1}", door_inside = "[E] Porta",
  for_sale = "À venda: {1}", blip_owned = "Casa: {1}",
  buy = "Comprar", buy_confirm = "Comprar {1} por {2} $?", visit = "Visitar", enter = "Entrar", ring = "Tocar a campainha",
  lock = "Trancar a porta", unlock = "Destrancar a porta", raid = "Arrombar a porta",
  leave = "Sair", stash = "Depósito", wardrobe = "Guarda-roupa", manage = "Gerenciar",
  keys = "Chaves", give_key = "Dar uma chave para a pessoa mais próxima", remove_key = "Pegar de volta: {1}", no_keys = "Ninguém mais tem chave.",
  sell = "Revender por {1} $", sell_confirm = "Vender {1} por {2} $? As chaves são recolhidas.",
  bought = "{1} agora é sua.", sold = "Vendida por {1} $.",
  key_given = "{1} agora tem uma chave.", key_got = "Você ganhou uma chave de {1}.", key_removed = "Chave recolhida.",
  nobody_near = "Ninguém perto de você.", nobody_home = "Ninguém atende.",
  ring_title = "Campainha", ring_text = "{1} toca a campainha.", ring_refused = "Ninguém atende.",
  locked = "Porta trancada.", unlocked = "Porta destrancada.", raiding = "Arrombando a porta",
  -- Staff
  admin_title = "Imóveis", admin_create = "Criar um imóvel aqui", admin_list = "Todos os imóveis ({1})",
  admin_label = "Nome", admin_interior = "Interior", admin_price = "Preço", admin_id = "Id (vazio: automático)",
  admin_created = "Imóvel {1} criado.", admin_delete = "Apagar", admin_delete_confirm = "Apagar {1}? O dono perde o imóvel.",
  admin_deleted = "Imóvel apagado.", admin_owner = "Definir o dono (ID do cidadão, vazio: ninguém)", admin_goto = "Ir até a porta",
  admin_move = "Mover a porta para cá", admin_moved = "Porta movida.", admin_help = "Gerenciar os imóveis (staff)",
  owner_none = "À venda", owner_of = "Dono: {1}",
  no_money = "Dinheiro insuficiente no banco.",
  key_copy = "Fazer uma cópia da chave", key_copy_help = "Uma chave nova, no seu inventário: dê para quem você quiser.", key_copied = "Cópia feita: a chave está no seu inventário.",
  locks = "Trocar as fechaduras", locks_help = "Nenhuma chave feita antes vai abrir mais. Você recebe a chave nova.",
  locks_confirm = "Trocar as fechaduras por {1} $? Todas as outras chaves param de funcionar.", locks_done = "Fechaduras trocadas: aqui está a chave nova.",
  no_room = "Não há espaço no seu inventário para a chave nova.",
  locksmith = "Chamar um chaveiro (chaves perdidas)",
}
