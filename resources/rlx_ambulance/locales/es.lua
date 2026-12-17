-- RLX Ambulance: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  -- F6
  revive = "Reanimar", revive_desc = "RCP a la persona inconsciente más cercana.",
  heal_small = "Tratar una herida leve", heal_small_desc = "Una venda: recupera algo de salud.",
  heal_big = "Tratar una herida grave", heal_big_desc = "Un botiquín: salud completa.",
  diagnose = "Diagnosticar", diagnose_desc = "El estado de la persona más cercana.",
  put_in = "Meter en el vehículo", put_in_desc = "La persona más cercana, en el vehículo más cercano.",
  take_out = "Sacar del vehículo", take_out_desc = "La persona más cercana sale.",
  not_dead = "Esta persona no está inconsciente.", is_dead = "Esta persona está inconsciente: reanímala primero.",
  need_item = "Necesitas: {1}.", reviving = "RCP...", healing = "Tratando...",
  revived = "{1} vuelve a estar con nosotros.", reward = "Recompensa: {1} $.", healed_by = "Te han atendido.", heal_done = "Tratamiento hecho.",
  diag_dead = "{1}: inconsciente desde hace {2}.", diag_alive = "{1}: salud {2} %.", diag_min = "{1} min", diag_sec = "{1} s",
  no_vehicle = "No hay ningún vehículo cerca.", no_seat = "No hay asiento libre.", not_in_vehicle = "Esta persona no está en un vehículo.",
  -- Socorro
  key_distress = "Pedir ayuda (inconsciente)",
  hint_distress = "[{1}] Pedir ayuda", hint_sent = "Ayuda solicitada: {1} {1|paramédico|paramédicos} de servicio.", hint_nobody = "Aviso enviado, pero no hay ningún paramédico de servicio.",
  distress_title = "Persona inconsciente", distress_text = "{1} necesita ayuda.", distress_wait = "Ya se pidió ayuda: espera {1} s.",
  -- Lugares
  cloakroom = "Vestuario", cloakroom_help = "[E] Vestuario",
  duty_on = "Entrar de servicio", duty_off = "Salir de servicio", now_on_duty = "Estás de servicio.", now_off_duty = "Estás fuera de servicio.",
  uniform = "Uniforme de trabajo", civilian = "Ropa de civil",
  pharmacy = "Farmacia", pharmacy_help = "[E] Farmacia", take_item = "Coger", have = "tienes {1}/{2}", took = "Coges {1} x{2}.", too_heavy = "Demasiado pesado.", full = "Ya tienes suficiente.",
  garage = "Vehículos", garage_help = "[E] Vehículos", store = "Guardar el vehículo", spot_taken = "El sitio está ocupado.", spawned = "Vehículo fuera: {1}.", stored = "Vehículo guardado.", nothing_to_store = "No hay ningún vehículo de servicio cerca.", spawn_failed = "El vehículo no pudo salir: {1}",
  reception = "Recepción", reception_help = "[E] Recibir atención", reception_text = "¿Recibir atención por {1} $?", reception_ems = "Hay un paramédico de servicio: /ems <mensaje>.", reception_progress = "Tratamiento...", reception_done = "Te han atendido.", no_money = "No tienes suficiente dinero.",
  off_duty = "No estás de servicio.",
}

Labels = Labels or {}

Labels.es = { ["Character"] = "Personaje", ["Lifeguard SUV"] = "SUV de socorrista", ["Hospital"] = "Hospital" }
