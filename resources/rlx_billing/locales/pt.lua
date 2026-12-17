-- RLX Billing: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  title = "Minhas contas", none = "Nenhuma conta para pagar.", from = "De {1}",
  pay_title = "Pagar esta conta?", pay_text = "{1}: {2} $ para {3}",
  paid = "Conta paga: {1} $.", received_bill = "Nova conta de {1}: {2} $ ({3}). /bills para pagar.",
  sent = "Conta enviada para {1}: {2} $.", bill_paid = "{1} pagou sua conta de {2} $.",
  no_money = "Dinheiro insuficiente no banco.", cannot_bill = "Você precisa estar em serviço em uma empresa para cobrar.",
  too_far = "O cliente está longe demais.", invalid = "Quantia inválida.", self = "Você não pode cobrar de si mesmo.",
  default_label = "Conta",
  action_label = "Cobrar", action_desc = "Enviar uma conta para a pessoa mais próxima.", field_amount = "Quantia", field_label = "Motivo", log_paid = "Conta paga", bill_help = "Cobrar um cliente (em serviço em uma empresa)", system = "Sistema", bills_help = "Ver e pagar suas contas",
}
