-- RLX: offline characters (boss menus, admin, delayed payments).
-- If the character is in game, these functions go through their xPlayer;
-- otherwise they write to the database. During a write, the character cannot
-- be loaded (Characters.alone).
-- They all wait for the database.

Offline = {}

DB.SQL.employees = "SELECT id, citizenid, firstname, lastname, job_grade, last_played FROM rlx_characters WHERE job = ? AND deleted = 0 ORDER BY job_grade DESC, lastname, firstname"
DB.SQL.gang_members = "SELECT id, citizenid, firstname, lastname, gang_grade, last_played FROM rlx_characters WHERE gang = ? AND deleted = 0 ORDER BY gang_grade DESC, lastname, firstname"
DB.SQL.char_set_job = "UPDATE rlx_characters SET job = ?, job_grade = ? WHERE citizenid = ? AND deleted = 0"
DB.SQL.char_set_gang = "UPDATE rlx_characters SET gang = ?, gang_grade = ? WHERE citizenid = ? AND deleted = 0"
DB.SQL.char_accounts_get = "SELECT id, accounts FROM rlx_characters WHERE citizenid = ? AND deleted = 0"
DB.SQL.char_accounts_set = "UPDATE rlx_characters SET accounts = ? WHERE id = ?"

-- { charId, citizenid, lsmpId, firstname, lastname, online = source|nil }
function Offline.getCharacter(citizenid)
  local src = PlayerByCitizen[citizenid]
  local rows, err = DB.run("char_by_citizenid", { tostring(citizenid) })
  if not rows then return nil, err end
  local r = rows[1]
  if not r then return nil end
  return { charId = r.id, citizenid = citizenid, lsmpId = r.lsmp_id, firstname = r.firstname, lastname = r.lastname, online = src }
end

-- The database, corrected by the players in game (their job may have changed
-- since the last save: hired, fired, promoted just now).
local function members(sql, name, gradeKey)
  local rows, err = DB.run(sql, { tostring(name) })
  if not rows then return nil, err end
  local isJob = gradeKey == "job_grade"
  local out, seen = {}, {}
  for _, r in ipairs(rows) do
    local src = PlayerByCitizen[r.citizenid]
    local P = src and Players[src]
    local current = P and (isJob and P.job or P.gang)
    if not P or current == name then
      seen[r.citizenid] = true
      out[#out + 1] = {
        charId = r.id, citizenid = r.citizenid, name = r.firstname .. " " .. r.lastname,
        grade = P and (isJob and P.jobGrade or P.gangGrade) or r[gradeKey],
        online = src, lastPlayed = r.last_played,
      }
    end
  end
  for src, P in pairs(Players) do
    if not seen[P.citizenid] and (isJob and P.job or P.gang) == name then
      out[#out + 1] = {
        charId = P.charId, citizenid = P.citizenid, name = P:getName(),
        grade = isJob and P.jobGrade or P.gangGrade, online = src, lastPlayed = lsmp.nowMs(),
      }
    end
  end
  table.sort(out, function(a, b)
    if a.grade ~= b.grade then return a.grade > b.grade end
    return a.name < b.name
  end)
  return out
end

-- The employees of a job (in game or not).
function Offline.getEmployees(job) return members("employees", job, "job_grade") end
function Offline.getGangMembers(gang) return members("gang_members", gang, "gang_grade") end

local function guarded(citizenid, fn)
  local c, err = Offline.getCharacter(citizenid)
  if not c then return false, err or E("char_not_found") end
  -- They may have joined or left while the database answered: asked again now.
  local function online() return PlayerByCitizen[citizenid] and Players[PlayerByCitizen[citizenid]] or nil end
  local P = online()
  if P then return fn(c, P) end
  local ok, a, b = pcall(Characters.alone, c.charId, function() return fn(c, online()) end)
  if not ok then return false, tostring(a) end
  if a == nil then return false, b end
  return a, b
end
Offline.guarded = guarded

-- The accounts of a character out of the game, as saved. To be called alone (guarded).
function Offline.readAccounts(citizenid)
  local rows, err = DB.run("char_accounts_get", { citizenid })
  if not rows or not rows[1] then return nil, err or E("char_not_found") end
  return DB.decode(rows[1].accounts, {}), rows[1].id
end

-- The new balances after a change, or nil and the reason. Nothing is written.
function Offline.compute(accounts, account, amount)
  local new = (Util.toInt(accounts[account]) or 0) + amount
  if new < 0 and not Registry.accounts[account].allowNegative then return nil, E("not_enough_money") end
  accounts[account] = new
  return new
end

function Offline.setJob(citizenid, job, grade)
  local def = Registry.jobs[job]
  if not def then return false, E("cmd_bad_job", tostring(job)) end
  grade = Util.toInt(grade) or def.gradeList[1].grade
  if not def.grades[grade] then return false, E("cmd_bad_grade", grade) end
  return guarded(citizenid, function(c, P)
    if P then return P:setJob(job, grade) end
    local res, err = DB.run("char_set_job", { job, grade, citizenid })
    if not res then return false, err end
    lsmp.emit("rlx:offlineJobChanged", citizenid, job, grade)
    return res.affectedRows > 0
  end)
end

function Offline.setGang(citizenid, gang, grade)
  local def = Registry.gangs[gang]
  if not def then return false, E("cmd_bad_gang", tostring(gang)) end
  grade = Util.toInt(grade) or def.gradeList[1].grade
  if not def.grades[grade] then return false, E("cmd_bad_grade", grade) end
  return guarded(citizenid, function(c, P)
    if P then return P:setGang(gang, grade) end
    local res, err = DB.run("char_set_gang", { gang, grade, citizenid })
    if not res then return false, err end
    return res.affectedRows > 0
  end)
end

-- positive amount: adds; negative: removes (refused if the balance is not enough).
function Offline.addAccountMoney(citizenid, account, amount, reason)
  amount = Util.toInt(amount)
  if not amount or not Registry.accounts[account] then return false, E("invalid_amount") end
  return guarded(citizenid, function(c, P)
    if P then
      if amount >= 0 then return P:addAccountMoney(account, amount, reason) end
      return P:removeAccountMoney(account, -amount, reason)
    end
    local accounts, id = Offline.readAccounts(citizenid)
    if not accounts then return false, id end
    local new, why = Offline.compute(accounts, account, amount)
    if not new then return false, why end
    local ok, err = Store.commit({ { q = "char_accounts_set", p = { DB.encode(accounts), id } } })
    if not ok then return false, err end
    lsmp.emit("rlx:offlineMoneyChanged", citizenid, account, new, amount, reason or "unknown")
    return true
  end)
end
