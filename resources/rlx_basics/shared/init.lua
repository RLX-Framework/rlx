-- RLX Basics: T("key", ...) gives a text in the server's language (locales/).

T = RLX.Translator(Locales)

BasicsConfig = {
  -- City hall: new papers (ID card, license cards, registration papers) for those
  -- who lost theirs. Wrong place on your map? /movepoint, or change it here. false: none.
  cityHall = {
    coords = { x = -544.9, y = -204.2, z = 38.22 },   -- Los Santos City Hall, Rockford Hills
    prices = { id = 50, license = 25, papers = 25 },
  },
}
