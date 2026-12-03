-- RLX Whitelist: settings (texts: locales/).

WhitelistConfig = {
  -- Whitelist state when the server starts:
  --   nil   : change nothing (what is set in the admin panel stays);
  --   true  : always on;
  --   false : always off.
  enabledOnStart = nil,
}

T = RLX.Translator(Locales)