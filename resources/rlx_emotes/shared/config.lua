-- RLX Emotes: emotes (/emotes, /e <name>), walk styles (/walk),
-- hands up (X), crouch (Ctrl), fall down / get up (G, or /ragdoll).
-- The keys are RLX actions: each player changes them in the game settings (Esc > Settings > Key Bindings).
--
-- An emote: scenario = "WORLD_HUMAN_..." (game scenes, props
-- included) or dict + clip (+ flag: 49 = upper body looped, 1 =
-- looped, 0 = once).

EmotesConfig = {
  -- The keys are the RLX actions "handsup" (X, also cancels a running emote),
  -- "crouch" (Ctrl) and "ragdoll" (G: fall down, again: get up), defaults in
  -- rlx/shared/keys.lua. crouchKey: the game control kept off (stealth mode).
  crouchKey = 36,
}

local CELEB = "anim@mp_player_intcelebrationmale@"

Emotes = {
  { cat = { en = "Gestures", fr = "Gestes" }, list = {
    { name = "wave", label = { en = "Wave", fr = "Saluer de la main" }, dict = CELEB .. "wave", clip = "wave", flag = 48 },
    { name = "salute", label = { en = "Salute", fr = "Salut militaire" }, dict = CELEB .. "salute", clip = "salute", flag = 48 },
    { name = "thumbsup", label = { en = "Thumbs up", fr = "Pouce levé" }, dict = CELEB .. "thumbs_up", clip = "thumbs_up", flag = 48 },
    { name = "peace", label = { en = "Peace sign", fr = "Signe de paix" }, dict = CELEB .. "peace", clip = "peace", flag = 48 },
    { name = "facepalm", label = "Facepalm", dict = CELEB .. "face_palm", clip = "face_palm", flag = 48 },
    { name = "slowclap", label = { en = "Slow clap", fr = "Applaudir lentement" }, dict = CELEB .. "slow_clap", clip = "slow_clap", flag = 48 },
    { name = "noway", label = { en = "No way", fr = "Pas question" }, dict = CELEB .. "no_way", clip = "no_way", flag = 48 },
    { name = "shush", label = { en = "Shush", fr = "Chut" }, dict = CELEB .. "shush", clip = "shush", flag = 48 },
    { name = "kiss", label = { en = "Blow a kiss", fr = "Envoyer un bisou" }, dict = CELEB .. "blow_kiss", clip = "blow_kiss", flag = 48 },
    { name = "finger", label = { en = "The finger", fr = "Doigt d'honneur" }, dict = CELEB .. "finger", clip = "finger", flag = 48 },
    { name = "surrender", label = { en = "Surrender", fr = "Se rendre" }, dict = CELEB .. "surrender", clip = "surrender", flag = 48 },
    { name = "knuckles", label = { en = "Knuckle crunch", fr = "Craquer les doigts" }, dict = CELEB .. "knuckle_crunch", clip = "knuckle_crunch", flag = 48 },
    { name = "photo", label = { en = "Take a photo", fr = "Photographier" }, dict = CELEB .. "photography", clip = "photography", flag = 48 },
  } },
  { cat = { en = "Party", fr = "Fête" }, list = {
    { name = "airguitar", label = "Air guitar", dict = CELEB .. "air_guitar", clip = "air_guitar", flag = 1 },
    { name = "dj", label = "DJ", dict = CELEB .. "dj", clip = "dj", flag = 1 },
    { name = "rock", label = "Rock", dict = CELEB .. "rock", clip = "rock", flag = 1 },
    { name = "jazz", label = "Jazz hands", dict = CELEB .. "jazz_hands", clip = "jazz_hands", flag = 1 },
    { name = "chicken", label = { en = "Chicken", fr = "La poule" }, dict = CELEB .. "chicken_taunt", clip = "chicken_taunt", flag = 1 },
    { name = "party", label = { en = "Party", fr = "Faire la fête" }, scenario = "WORLD_HUMAN_PARTYING" },
    { name = "cheer", label = { en = "Cheer", fr = "Encourager" }, scenario = "WORLD_HUMAN_CHEERING" },
    { name = "musician", label = { en = "Play music", fr = "Jouer de la musique" }, scenario = "WORLD_HUMAN_MUSICIAN" },
  } },
  { cat = { en = "Waiting", fr = "Attendre" }, list = {
    { name = "lean", label = { en = "Lean", fr = "S'adosser" }, scenario = "WORLD_HUMAN_LEANING" },
    { name = "hangout", label = { en = "Hang out", fr = "Traîner" }, scenario = "WORLD_HUMAN_HANG_OUT_STREET" },
    { name = "phone", label = { en = "Phone", fr = "Téléphone" }, scenario = "WORLD_HUMAN_STAND_MOBILE" },
    { name = "map", label = { en = "Read a map", fr = "Lire une carte" }, scenario = "WORLD_HUMAN_TOURIST_MAP" },
    { name = "binoculars", label = { en = "Binoculars", fr = "Jumelles" }, scenario = "WORLD_HUMAN_BINOCULARS" },
    { name = "guard", label = { en = "Stand guard", fr = "Monter la garde" }, scenario = "WORLD_HUMAN_GUARD_STAND" },
    { name = "copidle", label = { en = "Cop idle", fr = "Policier en attente" }, scenario = "WORLD_HUMAN_COP_IDLES" },
    { name = "statue", label = "Statue", scenario = "WORLD_HUMAN_HUMAN_STATUE" },
    { name = "sitbench", label = { en = "Sit (bench)", fr = "S'asseoir (banc)" }, scenario = "PROP_HUMAN_SEAT_BENCH" },
    { name = "picnic", label = { en = "Picnic", fr = "Pique-nique" }, scenario = "WORLD_HUMAN_PICNIC" },
    { name = "sunbathe", label = { en = "Sunbathe", fr = "Bronzer" }, scenario = "WORLD_HUMAN_SUNBATHE_BACK" },
    { name = "sleep", label = { en = "Sleep (ground)", fr = "Dormir (sol)" }, scenario = "WORLD_HUMAN_BUM_SLUMPED" },
  } },
  { cat = { en = "Drink and smoke", fr = "Boire et fumer" }, list = {
    { name = "coffee", label = { en = "Coffee", fr = "Café" }, scenario = "WORLD_HUMAN_AA_COFFEE" },
    { name = "drink", label = { en = "Drink", fr = "Boire" }, scenario = "WORLD_HUMAN_DRINKING" },
    { name = "smoke", label = { en = "Smoke", fr = "Fumer" }, scenario = "WORLD_HUMAN_SMOKING" },
    { name = "joint", label = { en = "Smoke a joint", fr = "Fumer un joint" }, scenario = "WORLD_HUMAN_SMOKING_POT" },
  } },
  { cat = { en = "Work", fr = "Travail" }, list = {
    { name = "notes", label = { en = "Take notes", fr = "Prendre des notes" }, scenario = "WORLD_HUMAN_CLIPBOARD" },
    { name = "hammer", label = { en = "Hammer", fr = "Marteau" }, scenario = "WORLD_HUMAN_HAMMERING" },
    { name = "weld", label = { en = "Weld", fr = "Souder" }, scenario = "WORLD_HUMAN_WELDING" },
    { name = "sweep", label = { en = "Sweep", fr = "Balayer" }, scenario = "WORLD_HUMAN_JANITOR" },
    { name = "clean", label = { en = "Clean", fr = "Nettoyer" }, scenario = "WORLD_HUMAN_MAID_CLEAN" },
    { name = "garden", label = { en = "Garden", fr = "Jardiner" }, scenario = "WORLD_HUMAN_GARDENER_PLANT" },
    { name = "medic", label = { en = "Kneel and treat", fr = "Soigner à genoux" }, scenario = "CODE_HUMAN_MEDIC_KNEEL" },
    { name = "investigate", label = { en = "Investigate", fr = "Enquêter" }, scenario = "CODE_HUMAN_POLICE_INVESTIGATE" },
    { name = "film", label = { en = "Film with a phone", fr = "Filmer au téléphone" }, scenario = "WORLD_HUMAN_MOBILE_FILM_SHOCKING" },
    { name = "paparazzi", label = "Paparazzi", scenario = "WORLD_HUMAN_PAPARAZZI" },
    { name = "fish", label = { en = "Fish", fr = "Pêcher" }, scenario = "WORLD_HUMAN_STAND_FISHING" },
    { name = "bbq", label = "Barbecue", scenario = "PROP_HUMAN_BBQ" },
  } },
  { cat = "Sport", list = {
    { name = "pushups", label = { en = "Push-ups", fr = "Pompes" }, scenario = "WORLD_HUMAN_PUSH_UPS" },
    { name = "situps", label = { en = "Sit-ups", fr = "Abdos" }, scenario = "WORLD_HUMAN_SIT_UPS" },
    { name = "yoga", label = "Yoga", scenario = "WORLD_HUMAN_YOGA" },
    { name = "flex", label = { en = "Flex", fr = "Montrer ses muscles" }, scenario = "WORLD_HUMAN_MUSCLE_FLEX" },
    { name = "weights", label = { en = "Free weights", fr = "Haltères" }, scenario = "WORLD_HUMAN_MUSCLE_FREE_WEIGHTS" },
    { name = "jog", label = { en = "Jog in place", fr = "Trottiner sur place" }, scenario = "WORLD_HUMAN_JOG_STANDING" },
  } },
}

-- Walk styles (/walk): kept with the character.
WalkStyles = {
  { name = "normal", label = { en = "Normal", fr = "Normale" }, set = nil },
  { name = "confident", label = { en = "Confident", fr = "Assurée" }, set = "move_m@confident" },
  { name = "business", label = { en = "Business", fr = "Homme d'affaires" }, set = "move_m@business@a" },
  { name = "gangster", label = "Gangster", set = "move_m@gangster@generic" },
  { name = "tough", label = { en = "Tough guy", fr = "Dur à cuire" }, set = "move_m@tough_guy@" },
  { name = "shady", label = { en = "Shady", fr = "Louche" }, set = "move_m@shadyped@a" },
  { name = "hipster", label = "Hipster", set = "move_m@hipster@a" },
  { name = "hurry", label = { en = "Hurry", fr = "Pressée" }, set = "move_m@hurry@a" },
  { name = "sad", label = { en = "Sad", fr = "Triste" }, set = "move_m@sad@a" },
  { name = "injured", label = { en = "Injured", fr = "Blessée" }, set = "move_m@injured" },
  { name = "drunk", label = { en = "Drunk", fr = "Ivre" }, set = "move_m@drunk@verydrunk" },
  { name = "femme", label = { en = "Feminine", fr = "Féminine" }, set = "move_f@femme@" },
  { name = "heels", label = { en = "Heels", fr = "Talons" }, set = "move_f@heels@c" },
  { name = "sexy", label = "Sexy", set = "move_f@sexy@a" },
}

-- Walk style names saved by RLX before 0.10 (French): still understood.
LegacyWalkNames = { normale = "normal", assuree = "confident", affaires = "business", dur = "tough", louche = "shady", pressee = "hurry", triste = "sad", blessee = "injured", ivre = "drunk", talons = "heels" }

-- Labels written { en = "...", fr = "..." } become the server's language (Config.Locale of rlx).
RLX.Localize(Emotes); RLX.Localize(WalkStyles)
