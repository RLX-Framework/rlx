-- RLX Bank: textos em português (Brasil). {1}, {2}... são os valores passados para T().

Locales = Locales or {}

Locales.pt = {
  bank = "Banco", atm = "Caixa eletrônico",
  open_bank = "[E] Banco", open_atm = "[E] Caixa eletrônico",
  balance = "Saldo", cash = "Dinheiro",
  deposit = "Depositar", withdraw = "Sacar", transfer = "Transferir",
  amount = "Quantia", citizenid = "ID de cidadão do destinatário", reason = "Motivo",
  deposited = "Depositado: {1} $.", withdrawn = "Sacado: {1} $.",
  transferred = "Enviado {1} $ para {2}.", received = "Transferência recebida: {1} $ de {2}.",
  no_money = "Dinheiro insuficiente.", unknown = "Destinatário não encontrado.", self = "Você não pode transferir para si mesmo.",
  fee = "Taxa: {1} $",
  statement = "Extrato", statement_empty = "Nenhuma movimentação ainda.", statement_line = "{1} · saldo {2} $",
  log_transfer = "Transferência",
  iban_field = "Número da conta do destinatário (IBAN)", your_iban = "Sua conta: {1}",
  confirm_transfer = "Enviar {1} $ para {2}?\n{3}",
  card_order = "Pedir um cartão do banco", card_order_help = "Um cartão perdido ou roubado para de funcionar.",
  card_confirm = "Um cartão novo? Seus cartões antigos param de funcionar.", card_confirm_price = "Um cartão novo por {1} $? Seus cartões antigos param de funcionar.",
  card_done = "Aqui está seu novo cartão do banco.",
}

Labels = Labels or {}

Labels.pt = { ["Deposit"] = "Depósito", ["Withdrawal"] = "Saque", ["Bank card"] = "Cartão do banco", ["Transfer fee"] = "Taxa de transferência" }
