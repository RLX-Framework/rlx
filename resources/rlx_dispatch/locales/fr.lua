-- RLX Dispatch: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  calls = "Appels", calls_desc = "Les appels en cours de votre service.", no_calls = "Aucun appel en cours.",
  ago_now = "à l'instant", ago_min = "{1} min",
  taken_by = "pris par {1}", take = "Prendre l'appel (GPS)", gps = "GPS seulement", close = "Clore l'appel",
  taken = "Vous prenez l'appel n°{1}.", taken_other = "{1} prend l'appel n°{2}.", closed = "Appel n°{1} clos.",
  caller_taken = "Une unité arrive ({1}).", gps_set = "GPS réglé.",
  new_alert = "Appel n°{1} : {2}", new_alert_hint = "F6 > Appels, ou {1} : GPS",
  call_help = "Appeler {1} : /{2} <message>", call_param = "message",
  call_title = "Appel de {1}", call_sent = "Appel transmis : {1} unité(s) en service.", call_nobody = "Personne n'est en service : réessayez plus tard.",
  call_wait = "Attendez {1} s avant de rappeler.", call_empty = "Dites ce qui se passe : /{1} <message>",
  key_last = "Dernier appel : GPS", no_last = "Aucun appel récent.",
  card_call = "Appel n°{1}", card_gps = "GPS",
}
