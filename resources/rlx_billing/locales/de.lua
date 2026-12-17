-- RLX Billing: Texte auf Deutsch. {1}, {2}... sind die an T() übergebenen Werte.

Locales = Locales or {}

Locales.de = {
  title = "Meine Rechnungen", none = "Keine Rechnung zu bezahlen.", from = "Von {1}",
  pay_title = "Diese Rechnung bezahlen?", pay_text = "{1}: {2} $ an {3}",
  paid = "Rechnung bezahlt: {1} $.", received_bill = "Neue Rechnung von {1}: {2} $ ({3}). /bills zum Bezahlen.",
  sent = "Rechnung an {1} gesendet: {2} $.", bill_paid = "{1} hat deine Rechnung über {2} $ bezahlt.",
  no_money = "Nicht genug Geld auf der Bank.", cannot_bill = "Du musst in einer Firma im Dienst sein, um Rechnungen zu stellen.",
  too_far = "Der Kunde ist zu weit weg.", invalid = "Ungültiger Betrag.", self = "Du kannst dir selbst keine Rechnung stellen.",
  default_label = "Rechnung",
  action_label = "Rechnung stellen", action_desc = "Der nächsten Person eine Rechnung schicken.", field_amount = "Betrag", field_label = "Grund", log_paid = "Rechnung bezahlt", bill_help = "Einem Kunden eine Rechnung stellen (im Dienst in einer Firma)", system = "System", bills_help = "Deine Rechnungen ansehen und bezahlen",
}
