-- RLX Police: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  -- F6
  cuff = "Esposar / quitar esposas", cuff_desc = "La persona más cercana.",
  escort = "Escoltar", escort_desc = "Sujetar a la persona esposada más cercana (otra vez: soltar).",
  put_in = "Meter en el vehículo", put_in_desc = "La persona más cercana, en la parte de atrás del vehículo más cercano.",
  take_out = "Sacar del vehículo", take_out_desc = "La persona más cercana sale.",
  search = "Registrar", search_desc = "Revisar los bolsillos de la persona más cercana y confiscar.",
  fine = "Multa", fine_desc = "Una multa para la persona más cercana.",
  jail = "Enviar a prisión", jail_desc = "Penitenciaría de Bolingbroke.",
  idcard = "Comprobar identidad", idcard_desc = "El DNI de la persona más cercana.",
  licenses = "Licencias", licenses_desc = "Ver y retirar las licencias de la persona más cercana.",
  vehinfo = "Info del vehículo", vehinfo_desc = "Matrícula, modelo y propietario del vehículo más cercano.",
  unlock = "Abrir el vehículo", unlock_desc = "Forzar la cerradura del vehículo más cercano.",
  objects = "Objetos de carretera", objects_desc = "Colocar conos y vallas, o recoger uno.",
  -- Esposas, escolta, vehículo
  now_cuffed = "{1} está esposado.", now_free = "{1} ya no está esposado.", you_cuffed = "Estás esposado.", you_uncuffed = "Ya no estás esposado.",
  not_cuffed = "Esta persona no está esposada.", escort_on = "Escoltas a {1}.", escort_off = "Sueltas a {1}.",
  no_vehicle = "No hay ningún vehículo cerca.", no_seat = "No hay asiento libre.", not_in_vehicle = "Esta persona no está en un vehículo.",
  -- Registro
  search_ask = "{1} quiere registrarte.", search_refused = "La persona se niega.", search_title = "Registro: {1}",
  search_empty = "Nada que confiscar.", seize = "Confiscar", seize_count = "¿Cuántos?", seized = "Confiscado: {1} x{2}.", seized_target = "Un agente ha confiscado: {1} x{2}.",
  weapon = "Arma", ammo = "{1} {1|bala|balas}", cash = "Efectivo", dirty = "Dinero sucio", too_heavy = "Demasiado pesado para ti.",
  -- Multa
  fine_title = "Multa: {1}", fine_custom = "Otra cantidad", fine_amount = "Cantidad", fine_reason = "Motivo",
  fine_sent = "Multa de {1} $ por {2}.", fine_paid = "Te han multado con {1} $ ({2}).", fine_no_money = "No hay suficiente dinero en el banco: la multa no está pagada.",
  -- Prisión
  jail_minutes = "Minutos", jail_reason = "Motivo", jail_grade = "Tu rango es demasiado bajo.",
  jailed = "{1} va a prisión durante {2} min.", you_jailed = "Prisión: {1} min ({2}).", jail_left = "Prisión: {1}", released = "Eres libre.",
  jail_back = "No puedes salir de la prisión.", not_jailed = "Esta persona no está en prisión.", unjail_done = "{1} ha sido liberado.",
  unjail_help = "Liberar a un preso", jail_help = "Enviar a un jugador a prisión",
  -- Identidad, licencias, vehículos
  card_title = "DNI", card_born = "Nacimiento", card_citizen = "Ciudadano n.º", card_job = "Trabajo",
  no_licenses = "Ninguna licencia.", license_revoke = "¿Retirar: {1}?", license_revoked = "Licencia retirada: {1}.", license_revoked_target = "Un agente te ha retirado la licencia: {1}.",
  veh_info = "Matrícula {1} — {2} — propietario: {3}.", veh_unknown = "desconocido", veh_none = "nadie (sin registrar)",
  unlocking = "Forzando la cerradura...", unlocked = "Vehículo abierto.",
  -- Objetos
  place = "Colocar: {1}", remove_obj = "Recoger el objeto más cercano", placed = "Objeto colocado.", removed = "Objeto recogido.", no_object = "No hay ningún objeto de policía cerca.", too_many = "Has colocado demasiados objetos ({1}).", too_far = "Demasiado lejos.",
  -- Lugares
  cloakroom = "Vestuario", cloakroom_help = "[E] Vestuario",
  duty_on = "Entrar de servicio", duty_off = "Salir de servicio", now_on_duty = "Estás de servicio.", now_off_duty = "Estás fuera de servicio.",
  uniform = "Uniforme de trabajo", civilian = "Ropa de civil",
  armory = "Armería", armory_help = "[E] Armería", take = "Coger", give_back = "Devolver todas las armas de servicio", vest = "Chaleco antibalas", stash = "Almacén de la comisaría",
  weapon_taken = "Arma cogida.", weapons_back = "Armas de servicio devueltas.", vest_on = "Chaleco puesto.",
  need_cuffs = "Necesitas esposas (armería).", equipment_taken = "Cogido: está en tu inventario.", badge = "Tu placa", badge_taken = "Tu placa está en tu inventario.",
  garage = "Vehículos", garage_help = "[E] Vehículos", store = "Guardar el vehículo", spot_taken = "El sitio está ocupado.", spawned = "Vehículo fuera: {1}.", stored = "Vehículo guardado.", nothing_to_store = "No hay ningún vehículo de servicio cerca.", spawn_failed = "El vehículo no pudo salir: {1}",
  off_duty = "No estás de servicio.",
  -- Disparos
  shots_title = "Disparos", shots_text = "Se han oído disparos por aquí.",
}

-- Los nombres de la config, por su nombre en inglés.
Labels = Labels or {}

Labels.es = {
  ["Speeding"] = "Exceso de velocidad", ["Running a red light"] = "Saltarse un semáforo en rojo", ["Dangerous driving"] = "Conducción peligrosa",
  ["Driving without a license"] = "Conducir sin licencia", ["Insult to an officer"] = "Insulto a un agente", ["Carrying a weapon without a license"] = "Portar un arma sin licencia",
  ["Cone"] = "Cono", ["Barrier"] = "Valla", ["Police barrier"] = "Valla policial", ["Road works sign"] = "Señal de obras",
  ["Nightstick"] = "Porra", ["Flashlight"] = "Linterna", ["Taser"] = "Táser", ["Combat pistol"] = "Pistola de combate", ["Pump shotgun"] = "Escopeta de corredera",
  ["Carbine rifle"] = "Carabina", ["Cruiser"] = "Patrulla", ["Buffalo"] = "Buffalo", ["Interceptor"] = "Interceptor", ["Motorbike"] = "Moto",
  ["Transport van"] = "Furgón de traslado", ["Police station"] = "Comisaría",
}
