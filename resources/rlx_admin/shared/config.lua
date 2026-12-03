-- RLX Admin: settings (texts: locales/).
--
-- The staff menu opens with the "admin" action (F9 by default, Esc >
-- Settings > Key Bindings) or /admin, for players with the LS:MP permission
-- "rlx.admin". Each action then needs its own permission, so a moderator sees
-- only what they may do:
--   - actions that run an RLX command need that command's permission
--     (rlx.command.revive, rlx.command.goto, rlx.command.setjob...);
--   - the others: rlx.admin.ban, rlx.admin.unban, rlx.admin.warn,
--     rlx.admin.message, rlx.admin.god, rlx.admin.names, rlx.admin.reports,
--     rlx.admin.screen (watch live), rlx.admin.notes, rlx.admin.journal,
--     rlx.admin.all (everyone at once), rlx.admin.dev (Dev tab).
-- The "admin" group of LS:MP has everything ("*"). Every action is logged
-- (logs module, "admin" category, and the menu's Journal).

AdminConfig = {
  -- Players' reports: /report <message>. Seconds between two reports.
  reports = { enabled = true, cooldown = 60, max = 50 },
  -- Ban lengths offered (hours; 0 = permanent).
  banHours = { 1, 24, 72, 168, 720, 0 },
  -- Jail lengths offered (minutes).
  jailMinutes = { 5, 10, 20, 30, 60 },
  -- Weathers offered (/weather).
  weathers = { "auto", "CLEAR", "EXTRASUNNY", "CLOUDS", "OVERCAST", "RAIN", "THUNDER", "FOGGY", "SMOG", "SNOWLIGHT", "XMAS" },
  -- Vehicles offered in "Spawn a vehicle" (any other model can be typed).
  vehicles = { "adder", "zentorno", "sultan", "kuruma", "baller", "sanchez", "bati", "police", "ambulance", "flatbed", "frogger", "buzzard2" },
  -- Names and IDs over heads, player blips (self tools): distance in meters.
  namesDistance = 150.0,
  -- Entries kept in the journal (the panel's last actions).
  journalSize = 300,
  -- Dev tab: particle effects to try (RLX.PlayEffect), NPC models offered.
  effects = {
    { label = "Smoke", asset = "core", name = "exp_grd_grenade_smoke", duration = 6000 },
    { label = "Fireworks", asset = "scr_indep_fireworks", name = "scr_indep_firework_starburst", scale = 1.5 },
    { label = "Sparks", asset = "core", name = "ent_brk_sparking_wires", duration = 4000 },
    { label = "Water splash", asset = "core", name = "ent_sht_water", duration = 3000 },
  },
  pedModels = { "a_m_y_business_01", "s_m_m_doctor_01", "s_m_y_cop_01", "a_f_y_hipster_01", "g_m_y_ballaorig_01", "s_m_y_ammucity_01" },
  scenarios = { "WORLD_HUMAN_CLIPBOARD", "WORLD_HUMAN_SMOKING", "WORLD_HUMAN_GUARD_STAND", "WORLD_HUMAN_STAND_MOBILE", "WORLD_HUMAN_AA_COFFEE", "WORLD_HUMAN_MUSICIAN" },
}
