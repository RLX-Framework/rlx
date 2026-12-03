-- RLX Skin: settings (texts: locales/).

SkinConfig = {
  -- Open the editor by itself the first time a character spawns
  -- (apparence encore vide).
  openOnFirstSpawn = true,
  -- Editor categories on first run (all of them).
  firstSpawnCategories = { "heritage", "face", "hair", "overlays", "eyes", "clothes", "props" },
  -- Camera distance and height for each framing.
  cameras = {
    face = { distance = 0.75, height = 0.65 },
    body = { distance = 2.2, height = 0.2 },
    legs = { distance = 1.4, height = -0.55 },
  },
}

