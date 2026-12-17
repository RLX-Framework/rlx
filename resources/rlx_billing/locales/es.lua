-- RLX Billing: textos en español. {1}, {2}... son los valores dados a T().

Locales = Locales or {}

Locales.es = {
  title = "Mis facturas", none = "Ninguna factura que pagar.", from = "De {1}",
  pay_title = "¿Pagar esta factura?", pay_text = "{1}: {2} $ a {3}",
  paid = "Factura pagada: {1} $.", received_bill = "Nueva factura de {1}: {2} $ ({3}). /bills para pagar.",
  sent = "Factura enviada a {1}: {2} $.", bill_paid = "{1} ha pagado tu factura de {2} $.",
  no_money = "No hay suficiente dinero en el banco.", cannot_bill = "Debes estar de servicio en una empresa para facturar.",
  too_far = "El cliente está demasiado lejos.", invalid = "Cantidad no válida.", self = "No puedes facturarte a ti mismo.",
  default_label = "Factura",
  action_label = "Facturar", action_desc = "Enviar una factura a la persona más cercana.", field_amount = "Cantidad", field_label = "Motivo", log_paid = "Factura pagada", bill_help = "Facturar a un cliente (de servicio en una empresa)", system = "Sistema", bills_help = "Ver y pagar tus facturas",
}
