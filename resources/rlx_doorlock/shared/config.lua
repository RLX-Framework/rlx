-- RLX Doorlock: doors locked for everyone, opened by the right people.

DoorConfig = {
  -- How close to the door to lock / unlock it (E, the RLX "points" key).
  distance = 1.8,
  -- "Locked" / "Open" written at the middle of the door (between both leaves
  -- of a double door) for every player, up to this distance (0: never).
  stateDistance = 4.0,
  -- Who can create and remove doors in game (/doorcreate, /doorremove, /doors).
  permission = "rlx_doorlock.manage",
  -- Lockpicking a locked door (Alt on the door, "lockpick" item).
  lockpick = { item = "lockpick", seconds = 10, chance = 0.35, breakOnFail = true, enabled = true },
}

-- Doors of the map. Created in game with /doorcreate, they are saved apart
-- (no need to edit this file).
--   id: unique name; label: shown to admins (/doors)
--   doors: one or two door leaves (double doors), the model and where it stands
--   center: where "[E]" stands (optional: the leaves' average; /doorcreate measures it)
--   locked: state when the server starts
--   job: jobs and gangs that hold the key (a name or a list); onDuty, minGrade
--   item: an item that opens it (a key card); citizenids: characters that own it
--   permission: an LS:MP permission that opens it (staff)
--   autoLock: locks again by itself this many seconds after being opened
--   lockpick = false: cannot be lockpicked
-- The Mission Row doors below are the classic ones of the game's police
-- station.
Doors = {
  { id = "mrpd_front", label = { en = "Mission Row PD: entrance", fr = "Commissariat de Mission Row : entrée" }, locked = false, job = "police", lockpick = false,
    doors = {
      { model = "v_ilev_ph_door01", coords = { x = 434.747, y = -980.618, z = 30.839 } },
      { model = "v_ilev_ph_door002", coords = { x = 434.747, y = -983.215, z = 30.839 } },
    } },
  { id = "mrpd_locker", label = { en = "Mission Row PD: locker room", fr = "Commissariat de Mission Row : vestiaires" }, locked = true, job = "police",
    doors = { { model = "v_ilev_ph_gendoor004", coords = { x = 449.698, y = -986.469, z = 30.689 } } } },
  { id = "mrpd_captain", label = { en = "Mission Row PD: captain's office", fr = "Commissariat de Mission Row : bureau du capitaine" }, locked = true, job = "police", minGrade = 3,
    doors = { { model = "v_ilev_ph_gendoor002", coords = { x = 447.238, y = -980.630, z = 30.689 } } } },
  { id = "mrpd_armory", label = { en = "Mission Row PD: armory", fr = "Commissariat de Mission Row : armurerie" }, locked = true, job = "police", lockpick = false,
    doors = { { model = "v_ilev_arm_secdoor", coords = { x = 452.618, y = -982.702, z = 30.689 } } } },
  { id = "mrpd_downstairs", label = { en = "Mission Row PD: stairs to the cells", fr = "Commissariat de Mission Row : escalier des cellules" }, locked = true, job = "police",
    doors = {
      { model = "v_ilev_ph_gendoor005", coords = { x = 443.970, y = -989.033, z = 30.690 } },
      { model = "v_ilev_ph_gendoor005", coords = { x = 445.370, y = -988.705, z = 30.690 } },
    } },
  { id = "mrpd_cells", label = { en = "Mission Row PD: cells", fr = "Commissariat de Mission Row : cellules" }, locked = true, job = "police", lockpick = false,
    doors = { { model = "v_ilev_ph_cellgate", coords = { x = 463.815, y = -992.686, z = 24.915 } } } },
  { id = "mrpd_cell1", label = { en = "Cell 1", fr = "Cellule 1" }, locked = true, job = "police", lockpick = false,
    doors = { { model = "v_ilev_ph_cellgate", coords = { x = 462.381, y = -993.651, z = 24.915 } } } },
  { id = "mrpd_cell2", label = { en = "Cell 2", fr = "Cellule 2" }, locked = true, job = "police", lockpick = false,
    doors = { { model = "v_ilev_ph_cellgate", coords = { x = 462.331, y = -998.152, z = 24.915 } } } },
  { id = "mrpd_cell3", label = { en = "Cell 3", fr = "Cellule 3" }, locked = true, job = "police", lockpick = false,
    doors = { { model = "v_ilev_ph_cellgate", coords = { x = 462.704, y = -1001.920, z = 24.915 } } } },
  { id = "mrpd_roof", label = { en = "Mission Row PD: roof", fr = "Commissariat de Mission Row : toit" }, locked = true, job = "police",
    doors = { { model = "v_ilev_gtdoor02", coords = { x = 464.361, y = -984.678, z = 43.834 } } } },
}

RLX.Localize(Doors)
