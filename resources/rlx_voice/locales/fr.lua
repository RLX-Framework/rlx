-- RLX Voice: French texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.fr = {
  whisper = "Chuchoter", normal = "Normal", shout = "Crier",
  range_set = "Voix : {1} ({2} m).",
  proximity_off = "La voix de proximité est désactivée sur ce serveur : LS:MP la réserve aux serveurs dont le propriétaire a un abonnement Patreon. Votre portée est quand même enregistrée.",
  radio_joined = "Radio : fréquence {1}.", radio_left = "Radio éteinte.", radio_need_item = "Il vous faut une radio.",
  radio_restricted = "Fréquence réservée.", radio_bad = "Fréquence entre {1} et {2}.", radio_usage = "/radio <fréquence> ou /radio off", radio_help = "Rejoindre une fréquence radio (off : quitter)", freq_field = "Fréquence (0 = éteindre)",
}
