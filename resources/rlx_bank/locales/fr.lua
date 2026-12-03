-- RLX Bank: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  bank = "Banque", atm = "Distributeur",
  open_bank = "[E] Banque", open_atm = "[E] Distributeur",
  balance = "Solde", cash = "Liquide",
  deposit = "Déposer", withdraw = "Retirer", transfer = "Virement",
  amount = "Montant", citizenid = "Numéro de citoyen du destinataire", reason = "Motif",
  deposited = "Déposé : {1} $.", withdrawn = "Retiré : {1} $.",
  transferred = "Virement de {1} $ envoyé à {2}.", received = "Virement reçu : {1} $ de {2}.",
  no_money = "Pas assez d'argent.", unknown = "Destinataire introuvable.", self = "Vous ne pouvez pas vous virer de l'argent.",
  fee = "Frais : {1} $",
  statement = "Relevé", statement_empty = "Aucun mouvement pour l'instant.", statement_line = "{1} · solde {2} $",
  log_transfer = "Virement",
  iban_field = "Numéro de compte du bénéficiaire (IBAN)", your_iban = "Votre compte : {1}",
  confirm_transfer = "Envoyer {1} $ à {2} ?\n{3}",
  card_order = "Commander une carte bancaire", card_order_help = "Une carte perdue ou volée ne marche plus.",
  card_confirm = "Une nouvelle carte ? Vos anciennes cartes ne marcheront plus.", card_confirm_price = "Une nouvelle carte pour {1} $ ? Vos anciennes cartes ne marcheront plus.",
  card_done = "Voici votre nouvelle carte bancaire.",
}
