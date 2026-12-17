-- RLX Bank: Texte auf Deutsch. {1}, {2}... sind die an T() übergebenen Werte.

Locales = Locales or {}

Locales.de = {
  bank = "Bank", atm = "Geldautomat",
  open_bank = "[E] Bank", open_atm = "[E] Geldautomat",
  balance = "Kontostand", cash = "Bargeld",
  deposit = "Einzahlen", withdraw = "Abheben", transfer = "Überweisen",
  amount = "Betrag", citizenid = "Bürger-ID des Empfängers", reason = "Verwendungszweck",
  deposited = "Eingezahlt: {1} $.", withdrawn = "Abgehoben: {1} $.",
  transferred = "{1} $ an {2} gesendet.", received = "Überweisung erhalten: {1} $ von {2}.",
  no_money = "Nicht genug Geld.", unknown = "Empfänger nicht gefunden.", self = "Du kannst nicht an dich selbst überweisen.",
  fee = "Gebühr: {1} $",
  statement = "Kontoauszug", statement_empty = "Noch keine Bewegung.", statement_line = "{1} · Kontostand {2} $",
  log_transfer = "Überweisung",
  iban_field = "Kontonummer des Empfängers (IBAN)", your_iban = "Dein Konto: {1}",
  confirm_transfer = "{1} $ an {2} senden?\n{3}",
  card_order = "Eine Bankkarte bestellen", card_order_help = "Eine verlorene oder gestohlene Karte funktioniert nicht mehr.",
  card_confirm = "Eine neue Karte? Deine alten Karten funktionieren nicht mehr.", card_confirm_price = "Eine neue Karte für {1} $? Deine alten Karten funktionieren nicht mehr.",
  card_done = "Hier ist deine neue Bankkarte.",
}

Labels = Labels or {}

Labels.de = { ["Deposit"] = "Einzahlung", ["Withdrawal"] = "Abhebung", ["Bank card"] = "Bankkarte", ["Transfer fee"] = "Überweisungsgebühr" }
