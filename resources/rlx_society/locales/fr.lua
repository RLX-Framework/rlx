-- RLX Society: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  open = "[E] Gestion de l'entreprise", open_stash = "[E] Coffre de l'entreprise", stash = "Coffre de l'entreprise",
  title = "Entreprise", balance = "Compte", deposit = "Déposer", withdraw = "Retirer",
  employees = "Employés", hire = "Recruter le joueur le plus proche", amount = "Montant",
  promote = "Promouvoir", demote = "Rétrograder", fire = "Renvoyer", online = "en ville", offline = "absent",
  not_boss = "Vous n'êtes pas patron.", nobody = "Personne à côté de vous.", already = "Cette personne travaille déjà ici.",
  offer_title = "Offre d'emploi", offer_text = "{1} vous propose un poste : {2} ({3}).",
  hired = "{1} a rejoint l'entreprise.", refused = "Offre refusée.", welcome = "Bienvenue chez {1} !",
  promoted = "{1} est maintenant {2}.", fired = "{1} a été renvoyé.", cannot = "Impossible pour ce grade.",
  deposited = "Déposé : {1} $.", withdrawn = "Retiré : {1} $.", no_money = "Pas assez d'argent.", log_deposit = "Dépôt", log_withdraw = "Retrait", log_employee = "Employé : {1}", company_help = "Gérer son entreprise (patrons)",
  transfer = "Virement", iban_field = "Numéro de compte du bénéficiaire (IBAN)", company_iban = "Compte de l'entreprise : {1}",
  confirm_transfer = "Envoyer {1} $ à {2} ?\n{3}", transferred = "Envoyé : {1} $ à {2}.", amount_label = "Montant",
  log_hire = "Recrutement", statement = "Relevé", statement_empty = "Aucun mouvement pour l'instant.", statement_line = "{1} · solde {2} $",
}
