-- RLX Dispatch: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  calls = "Avisos", calls_desc = "Los avisos en curso de tu servicio.", no_calls = "Ningún aviso en curso.",
  ago_now = "ahora", ago_min = "{1} min",
  taken_by = "atendido por {1}", take = "Atender el aviso (GPS)", gps = "Solo GPS", close = "Cerrar el aviso",
  taken = "Atiendes el aviso #{1}.", taken_other = "{1} atiende el aviso #{2}.", closed = "Aviso #{1} cerrado.",
  caller_taken = "Una unidad va en camino ({1}).", gps_set = "GPS fijado.",
  new_alert = "Aviso #{1}: {2}", new_alert_hint = "F6 > Avisos, o {1}: GPS",
  call_help = "Llamar a {1}: /{2} <mensaje>", call_param = "mensaje",
  call_title = "Llamada de {1}", call_sent = "Llamada enviada: {1} {1|unidad|unidades} de servicio.", call_nobody = "No hay nadie de servicio: inténtalo más tarde.",
  call_wait = "Espera {1} s antes de volver a llamar.", call_empty = "Di lo que pasa: /{1} <mensaje>",
  key_last = "Último aviso: GPS", no_last = "Ningún aviso reciente.",
  card_call = "Aviso #{1}", card_gps = "GPS",
}

Labels = Labels or {}
Labels.es = { ["Jobs"] = "Trabajos" }
