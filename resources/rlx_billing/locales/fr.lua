-- RLX Billing: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  title = "Mes factures", none = "Aucune facture à payer.", from = "De {1}",
  pay_title = "Payer cette facture ?", pay_text = "{1} : {2} $ à {3}",
  paid = "Facture payée : {1} $.", received_bill = "Nouvelle facture de {1} : {2} $ ({3}). /bills pour payer.",
  sent = "Facture envoyée à {1} : {2} $.", bill_paid = "{1} a payé votre facture de {2} $.",
  no_money = "Pas assez d'argent en banque.", cannot_bill = "Vous devez être en service dans une entreprise pour facturer.",
  too_far = "Le client est trop loin.", invalid = "Montant invalide.", self = "Vous ne pouvez pas vous facturer.",
  default_label = "Facture",
  action_label = "Facturer", action_desc = "Envoyer une facture à la personne la plus proche.", field_amount = "Montant", field_label = "Motif", log_paid = "Facture payée", bill_help = "Facturer un client (en service dans une entreprise)", system = "Système", bills_help = "Voir et payer ses factures",
}
