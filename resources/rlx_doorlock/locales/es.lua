-- RLX Doorlock: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  lock = "Cerrar la puerta con llave", unlock = "Abrir la puerta", locked = "Puerta cerrada con llave.", unlocked = "Puerta abierta.",
  state_locked = "~r~Cerrada", state_open = "~g~Abierta", no_key = "No tienes la llave de esta puerta.",
  lockpicking = "Forzando la cerradura...", picked = "Cerradura forzada.", pick_failed = "Fallido.", pick_broke = "La ganzúa se ha roto.", not_locked = "Esta puerta no está cerrada.",
  target_pick = "Forzar la cerradura", perm = "Crear y quitar puertas con cerradura",
  create_help = "Crear una puerta con cerradura (apúntala)", remove_help = "Quitar la puerta con cerradura más cercana", list_help = "Lista de puertas con cerradura",
  aim = "Apunta a una puerta (dos para puertas dobles).", hint_pick = "Elegir la puerta", hint_done = "Terminar", hint_cancel = "Cancelar",
  not_door = "Eso no es una puerta (ningún objeto apuntado).", picked_door = "Puerta {1} elegida.", cancelled = "Creación cancelada.",
  form_title = "Nueva puerta", form_label = "Nombre", form_job = "Trabajos o bandas (separados por comas)", form_item = "Objeto que la abre (opcional)",
  form_locked = "Al iniciar", opt_locked = "Cerrada", opt_open = "Abierta", form_autolock = "Se vuelve a cerrar sola (segundos, 0: no)",
  created = "Puerta \"{1}\" creada.", removed = "Puerta \"{1}\" quitada.", none_near = "Ninguna puerta creada en juego a menos de 3 m.",
  config_door = "Esta puerta viene de la config: quítala de shared/config.lua.", list = "{1} {1|puerta|puertas}: {2}", refused = "Rechazado: {1}",
}

Labels = Labels or {}

Labels.es = {
  ["Mission Row PD: entrance"] = "Comisaría Mission Row: entrada", ["Mission Row PD: locker room"] = "Comisaría Mission Row: vestuario",
  ["Mission Row PD: captain's office"] = "Comisaría Mission Row: despacho del capitán", ["Mission Row PD: armory"] = "Comisaría Mission Row: armería",
  ["Mission Row PD: stairs to the cells"] = "Comisaría Mission Row: escalera a los calabozos", ["Mission Row PD: cells"] = "Comisaría Mission Row: calabozos",
  ["Cell 1"] = "Calabozo 1", ["Cell 2"] = "Calabozo 2", ["Cell 3"] = "Calabozo 3", ["Mission Row PD: roof"] = "Comisaría Mission Row: tejado",
}
