-- RLX Society: the companies' boss menu (jobs with society = true).
--
-- One point per company (boss office), plus the /company command
-- for bosses, wherever they are (SocietyConfig.command).
-- Only the job's isBoss grades have access.

SocietyConfig = {
  -- /company opens the menu anywhere (for bosses).
  command = true,
  -- Max distance to hire the closest player.
  hireDistance = 4.0,
  -- Lines shown by "Statement" (the last movements of the company account).
  statementLines = 20,
}

BossPoints = {
  police = { x = 448.4, y = -973.2, z = 30.69 },     -- Mission Row
  ambulance = { x = 335.7, y = -594.0, z = 43.28 },  -- Pillbox Medical
  mechanic = { x = -207.3, y = -1341.7, z = 34.9 },  -- Benny's
}

-- Company stash (RLX stashes module: "society:<job>"), for
-- every employee (min grade: Config.Stashes.societies.minGrade).
-- The police stash is in the armory menu of rlx_police (same room); without
-- rlx_police, add: police = { x = 452.3, y = -980.0, z = 30.69 }.
StashPoints = {
  ambulance = { x = 309.8, y = -568.6, z = 43.28 },  -- Pillbox Medical
  mechanic = { x = -199.6, y = -1318.4, z = 31.09 }, -- Benny's
}

