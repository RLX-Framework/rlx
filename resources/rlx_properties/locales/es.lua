-- RLX Properties: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  door = "[E] {1}", door_inside = "[E] Puerta",
  for_sale = "En venta: {1}", blip_owned = "Casa: {1}",
  buy = "Comprar", buy_confirm = "¿Comprar {1} por {2} $?", visit = "Visitar", enter = "Entrar", ring = "Tocar el timbre",
  lock = "Cerrar la puerta con llave", unlock = "Abrir la puerta", raid = "Forzar la puerta",
  leave = "Salir", stash = "Almacén", wardrobe = "Armario", manage = "Gestionar",
  keys = "Llaves", give_key = "Dar una llave a la persona más cercana", remove_key = "Recuperar: {1}", no_keys = "Nadie más tiene llave.",
  sell = "Revender por {1} $", sell_confirm = "¿Vender {1} por {2} $? Se recuperan sus llaves.",
  bought = "{1} es tuya.", sold = "Vendida por {1} $.",
  key_given = "{1} ya tiene una llave.", key_got = "Has recibido una llave de {1}.", key_removed = "Llave recuperada.",
  nobody_near = "No hay nadie cerca de ti.", nobody_home = "Nadie abre.",
  ring_title = "Timbre", ring_text = "{1} toca el timbre.", ring_refused = "Nadie abre.",
  locked = "Puerta cerrada con llave.", unlocked = "Puerta abierta.", raiding = "Forzando la puerta",
  -- Staff
  admin_title = "Viviendas", admin_create = "Crear una vivienda aquí", admin_list = "Todas las viviendas ({1})",
  admin_label = "Nombre", admin_interior = "Interior", admin_price = "Precio", admin_id = "Id (vacío: automático)",
  admin_created = "Vivienda {1} creada.", admin_delete = "Eliminar", admin_delete_confirm = "¿Eliminar {1}? Su propietario la pierde.",
  admin_deleted = "Vivienda eliminada.", admin_owner = "Fijar el propietario (ID de ciudadano, vacío: nadie)", admin_goto = "Ir a la puerta",
  admin_move = "Mover la puerta aquí", admin_moved = "Puerta movida.", admin_help = "Gestionar las viviendas (staff)",
  owner_none = "En venta", owner_of = "Propietario: {1}",
  no_money = "No hay suficiente dinero en el banco.",
  key_copy = "Hacer una copia de la llave", key_copy_help = "Una llave nueva, en tu inventario: dásela a quien quieras.", key_copied = "Copia hecha: la llave está en tu inventario.",
  locks = "Cambiar las cerraduras", locks_help = "Ninguna llave hecha antes abrirá ya. Recibes la llave nueva.",
  locks_confirm = "¿Cambiar las cerraduras por {1} $? Las demás llaves dejan de funcionar.", locks_done = "Cerraduras cambiadas: aquí tienes la llave nueva.",
  no_room = "No hay sitio en tu inventario para la llave nueva.",
  locksmith = "Llamar a un cerrajero (llaves perdidas)",
}
