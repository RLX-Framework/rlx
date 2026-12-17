-- RLX: your own texts, for any resource, without editing it.
--
-- Change a text: the resource, the language, the key (the key is in that
-- resource's locales/en.lua). Change a name written in a config (an item, a
-- job, a shop...): its English name, under labels. Keep this file when you
-- update RLX: the new files never replace it.
--
--   CustomTexts = {
--     rlx        = { en = { paycheck = "Salary: ${1}." } },
--     rlx_police = { fr = { cuff = "Passer les menottes" } },
--     labels     = { fr = { ["Bread"] = "Baguette" }, en = { ["Repair kit"] = "Toolbox" } },
--   }
--
-- Check the translations of every resource in the server console:
-- rlx locales (and rlx locales <language> template to start a new language).

CustomTexts = CustomTexts or {}
