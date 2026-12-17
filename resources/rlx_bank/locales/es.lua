-- RLX Bank: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  bank = "Banco", atm = "Cajero",
  open_bank = "[E] Banco", open_atm = "[E] Cajero",
  balance = "Saldo", cash = "Efectivo",
  deposit = "Depositar", withdraw = "Retirar", transfer = "Transferir",
  amount = "Cantidad", citizenid = "ID de ciudadano del destinatario", reason = "Motivo",
  deposited = "Depositado: {1} $.", withdrawn = "Retirado: {1} $.",
  transferred = "Enviados {1} $ a {2}.", received = "Transferencia recibida: {1} $ de {2}.",
  no_money = "No hay suficiente dinero.", unknown = "Destinatario no encontrado.", self = "No puedes transferirte a ti mismo.",
  fee = "Comisión: {1} $",
  statement = "Extracto", statement_empty = "Todavía no hay movimientos.", statement_line = "{1} · saldo {2} $",
  log_transfer = "Transferencia",
  iban_field = "Número de cuenta del destinatario (IBAN)", your_iban = "Tu cuenta: {1}",
  confirm_transfer = "¿Enviar {1} $ a {2}?\n{3}",
  card_order = "Pedir una tarjeta bancaria", card_order_help = "Una tarjeta perdida o robada deja de funcionar.",
  card_confirm = "¿Una tarjeta nueva? Tus tarjetas antiguas dejan de funcionar.", card_confirm_price = "¿Una tarjeta nueva por {1} $? Tus tarjetas antiguas dejan de funcionar.",
  card_done = "Aquí tienes tu nueva tarjeta bancaria.",
}

Labels = Labels or {}

Labels.es = { ["Deposit"] = "Depósito", ["Withdrawal"] = "Retirada", ["Bank card"] = "Tarjeta bancaria", ["Transfer fee"] = "Comisión de transferencia" }
