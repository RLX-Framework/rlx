-- RLX UI: English texts. Another language: copy this file as locales/<code>.lua
-- (de.lua, es.lua...), translate the values, keep the keys. {1}, {2}... are
-- the values given to T(). The server's language is Config.Locale of rlx.

Locales = Locales or {}

Locales.en = {
  ui_ok = "OK",
  ui_cancel = "Cancel",
  ui_yes = "Yes",
  ui_no = "No",
  ui_confirm = "Confirm",
  ui_required = "\"{1}\" is required.",
  ui_min = "\"{1}\": at least {2}.",
  ui_max = "\"{1}\": at most {2}.",
  ui_keys_title = "RLX keys", ui_keys_help = "Click a key, then press the one you want (Esc: cancel). Saved with your account.",
  ui_press_key = "Press…", ui_default = "Default", ui_close = "Close",
  ui_menu_keys = "Enter: choose   ·   Backspace: close",
  request_accept = "Accept", request_deny = "Refuse", request_waiting = "+{1} waiting",
}
