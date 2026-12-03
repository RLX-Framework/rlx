-- RLX: starting jobs and gangs.
--
-- Each job has grades numbered from 0. "salary": the pay of
-- each interval (Config.Paycheck). "isBoss": the grade manages the company.
-- "defaultDuty": on duty on connection. "society = true": the job has a
-- company account (societies module). "duty = false": job without
-- any notion of duty (always paid).
--
-- Another resource can add or replace some while running:
--   RLX.RegisterJob("taxi", { label = "Taxi", grades = { { grade = 0, name = "driver", label = "Chauffeur", salary = 80 } } })

Jobs = {
  unemployed = {
    label = { en = "Unemployed", fr = "Sans emploi" },
    duty = false,
    grades = {
      { grade = 0, name = "unemployed", label = { en = "Unemployed", fr = "Chômeur" }, salary = 50 },
    },
  },
  police = {
    label = "LSPD",
    type = "leo",
    society = true,
    defaultDuty = false,
    grades = {
      { grade = 0, name = "recruit",    label = "Cadet", salary = 120 },
      { grade = 1, name = "officer",    label = { en = "Officer", fr = "Officier" }, salary = 160 },
      { grade = 2, name = "sergeant",   label = { en = "Sergeant", fr = "Sergent" }, salary = 200 },
      { grade = 3, name = "lieutenant", label = "Lieutenant", salary = 240 },
      { grade = 4, name = "chief",      label = { en = "Chief", fr = "Chef" }, salary = 300, isBoss = true },
    },
  },
  ambulance = {
    label = "EMS",
    type = "ems",
    society = true,
    defaultDuty = false,
    grades = {
      { grade = 0, name = "trainee", label = { en = "Trainee", fr = "Stagiaire" }, salary = 110 },
      { grade = 1, name = "medic",   label = { en = "Paramedic", fr = "Ambulancier" }, salary = 150 },
      { grade = 2, name = "doctor",  label = { en = "Doctor", fr = "Médecin" }, salary = 200 },
      { grade = 3, name = "chief",   label = { en = "Director", fr = "Directeur" }, salary = 260, isBoss = true },
    },
  },
  mechanic = {
    label = { en = "Mechanic", fr = "Mécano" },
    society = true,
    defaultDuty = false,
    grades = {
      { grade = 0, name = "apprentice", label = { en = "Apprentice", fr = "Apprenti" }, salary = 90 },
      { grade = 1, name = "mechanic",   label = { en = "Mechanic", fr = "Mécanicien" }, salary = 130 },
      { grade = 2, name = "boss",       label = { en = "Boss", fr = "Patron" }, salary = 180, isBoss = true },
    },
  },
}

Gangs = {
  none = {
    label = { en = "None", fr = "Aucun" },
    grades = {
      { grade = 0, name = "none", label = { en = "None", fr = "Aucun" } },
    },
  },
  ballas = {
    label = "Ballas",
    grades = {
      { grade = 0, name = "recruit", label = { en = "Recruit", fr = "Recrue" } },
      { grade = 1, name = "member",  label = { en = "Member", fr = "Membre" } },
      { grade = 2, name = "boss",    label = { en = "Boss", fr = "Chef" }, isBoss = true },
    },
  },
  vagos = {
    label = "Vagos",
    grades = {
      { grade = 0, name = "recruit", label = { en = "Recruit", fr = "Recrue" } },
      { grade = 1, name = "member",  label = { en = "Member", fr = "Membre" } },
      { grade = 2, name = "boss",    label = { en = "Boss", fr = "Chef" }, isBoss = true },
    },
  },
}
