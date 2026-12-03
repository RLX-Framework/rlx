-- RLX Dispatch: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  calls = "Calls", calls_desc = "The current calls of your service.", no_calls = "No current call.",
  ago_now = "now", ago_min = "{1} min",
  taken_by = "taken by {1}", take = "Take the call (GPS)", gps = "GPS only", close = "Close the call",
  taken = "You take call #{1}.", taken_other = "{1} takes call #{2}.", closed = "Call #{1} closed.",
  caller_taken = "A unit is on its way ({1}).", gps_set = "GPS set.",
  new_alert = "Call #{1}: {2}", new_alert_hint = "F6 > Calls, or {1}: GPS",
  call_help = "Call {1}: /{2} <message>", call_param = "message",
  call_title = "Call from {1}", call_sent = "Call sent: {1} unit(s) on duty.", call_nobody = "Nobody is on duty: try again later.",
  call_wait = "Wait {1} s before calling again.", call_empty = "Say what is happening: /{1} <message>",
  key_last = "Last call: GPS", no_last = "No recent call.",
  card_call = "Call #{1}", card_gps = "GPS",
}
