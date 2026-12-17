-- RLX Dispatch: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  calls = "Chamados", calls_desc = "Os chamados em andamento do seu serviço.", no_calls = "Nenhum chamado em andamento.",
  ago_now = "agora", ago_min = "{1} min",
  taken_by = "assumido por {1}", take = "Assumir o chamado (GPS)", gps = "Só GPS", close = "Encerrar o chamado",
  taken = "Você assumiu o chamado #{1}.", taken_other = "{1} assumiu o chamado #{2}.", closed = "Chamado #{1} encerrado.",
  caller_taken = "Uma unidade está a caminho ({1}).", gps_set = "GPS marcado.",
  new_alert = "Chamado #{1}: {2}", new_alert_hint = "F6 > Chamados, ou {1}: GPS",
  call_help = "Chamar {1}: /{2} <mensagem>", call_param = "mensagem",
  call_title = "Chamado de {1}", call_sent = "Chamado enviado: {1} {1|unidade|unidades} em serviço.", call_nobody = "Ninguém em serviço: tente de novo mais tarde.",
  call_wait = "Espere {1} s antes de chamar de novo.", call_empty = "Diga o que está acontecendo: /{1} <mensagem>",
  key_last = "Último chamado: GPS", no_last = "Nenhum chamado recente.",
  card_call = "Chamado #{1}", card_gps = "GPS",
}

Labels = Labels or {}
Labels.pt = { ["Jobs"] = "Empregos" }
