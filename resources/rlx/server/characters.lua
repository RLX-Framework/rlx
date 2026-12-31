-- RLX: accounts and characters (list, creation, choice, deletion,
-- logging a character out).
--
-- The client asks "rlx:session" on arrival, then "rlx:selectCharacter" or
-- "rlx:createCharacter". The built-in screen (client/characters.lua) does it;
-- another resource can replace it (Config.CharacterUI = false).

Characters = {}
Sessions = {}       -- [source] = { lsmpId, guest, name, maxChars, chars = {...} }
local GuestChars = {} -- [source] = { [charId] = row }
local guestIds = 0

local ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

---------------------------------------------------------------------------
-- Checks
---------------------------------------------------------------------------

-- Letters (accents included), spaces, hyphens, apostrophes. Returns the name
-- clean (single spaces, first letter in upper case) or nil.
function Characters.cleanName(s)
  if type(s) ~= "string" then return nil end
  s = Util.trim(s):gsub("%s+", " ")
  local len = utf8.len(s)
  local id = Config.Identity
  if not len or len < id.nameMin or len > id.nameMax then return nil end
  -- Letters only (accents included: À to ÿ and beyond), spaces, ' and -.
  local letters = 0
  for _, cp in utf8.codes(s) do
    local letter = (cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122) or (cp >= 0xC0 and cp ~= 0xD7 and cp ~= 0xF7)
    if letter then
      letters = letters + 1
    elseif cp ~= 32 and cp ~= 39 and cp ~= 45 then
      return nil
    end
  end
  if letters < id.nameMin then return nil end
  return (s:gsub("^%l", string.upper))
end

local DAYS = { 31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

function Characters.cleanDob(s)
  if type(s) ~= "string" then return nil end
  local y, m, d = s:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  y, m, d = tonumber(y), tonumber(m), tonumber(d)
  if not y or y < Config.Identity.minYear or y > Config.Identity.maxYear then return nil end
  if m < 1 or m > 12 or d < 1 or d > DAYS[m] then return nil end
  if m == 2 and d == 29 and not ((y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0) then return nil end
  return string.format("%04d-%02d-%02d", y, m, d)
end

local function newCitizenId()
  for _ = 1, 20 do
    local bytes = lsmp.randomBytes(8)
    local out = {}
    for i = 1, 8 do
      local b = bytes:byte(i) % #ALPHABET + 1
      out[i] = ALPHABET:sub(b, b)
    end
    local id = table.concat(out)
    local taken = DB.run("citizenid_taken", { id })
    if taken and #taken == 0 then return id end
  end
  return nil
end

---------------------------------------------------------------------------
-- Portraits (taken by the client in an LS:MP render scene, table rlx_photos)
---------------------------------------------------------------------------

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_photos (
    citizenid VARCHAR(16) NOT NULL PRIMARY KEY,
    photo MEDIUMTEXT NOT NULL,
    updated BIGINT NOT NULL
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]
DB.SQL.photo_get = "SELECT photo FROM rlx_photos WHERE citizenid = ?"
DB.SQL.photo_save = "INSERT INTO rlx_photos (citizenid, photo, updated) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE photo = VALUES(photo), updated = VALUES(updated)"

local photoCache, photoAt = {}, {}

-- citizenid (or charId of a character in game) -> "data:image/...;base64,..." or nil.
function Characters.getPhoto(who)
  local cid = who
  if Util.toInt(who) and PlayerByChar[Util.toInt(who)] then cid = Players[PlayerByChar[Util.toInt(who)]].citizenid end
  if type(cid) ~= "string" then return nil end
  if photoCache[cid] ~= nil then return photoCache[cid] or nil end
  local rows = DB.run("photo_get", { cid })
  local p = rows and rows[1] and rows[1].photo or false
  photoCache[cid] = p
  return p or nil
end

function Characters.savePhoto(src, dataUrl)
  local P = Players[src]
  if not P or P.guest then return nil end
  if type(dataUrl) ~= "string" or #dataUrl > 400000 or not dataUrl:match("^data:image/[%w]+;base64,[%w%+/=]+$") then
    return nil, "invalid picture"
  end
  -- No more than one photo every 10 s per player.
  local now = lsmp.getTickCount()
  if photoAt[src] and now - photoAt[src] < 10000 then return nil, "too early: wait a few seconds" end
  photoAt[src] = now
  local res, err = DB.run("photo_save", { P.citizenid, dataUrl, lsmp.nowMs() })
  if not res then return nil, err end
  photoCache[P.citizenid] = dataUrl
  lsmp.emit("rlx:photoChanged", src, P.citizenid)
  return true
end

lsmp.on("playerLeave", function(src) photoAt[src] = nil end)

---------------------------------------------------------------------------
-- Session (the arriving account)
---------------------------------------------------------------------------

-- An account's balance on the character screen: the account, plus the
-- banknotes carried when it is money carried as items (cash).
local function carried(row, accounts, name)
  local n = Util.toInt(accounts[name]) or 0
  local item = Player.moneyItem(name)
  if item then
    for _, st in ipairs(DB.decode(row.inventory, {}) or {}) do
      if type(st) == "table" and st.name == item then n = n + (Util.toInt(st.count) or 0) end
    end
  end
  return n
end

local function summary(row)
  local accounts = DB.decode(row.accounts, {})
  local job = Registry.jobs[row.job]
  local grade = job and job.grades[Util.toInt(row.job_grade) or 0]
  return {
    id = row.id,
    slot = row.slot,
    citizenid = row.citizenid,
    firstname = row.firstname,
    lastname = row.lastname,
    dob = row.dob,
    sex = row.sex,
    height = row.height,
    job = job and job.label or row.job,
    grade = grade and grade.label or "",
    money = carried(row, accounts, "money"),
    bank = Util.toInt(accounts.bank) or 0,
    lastPlayed = row.last_played,
  }
end

-- Characters are keyed on the LS:MP account. Without player verification
-- (VerifyLsmpIntegrity), an account id is only what the client claims:
-- said once in the console, at the first player whose id is not verified.
local verifyWarned = false
local function warnUnverified(src)
  if verifyWarned then return end
  local info = Util.api("perms", "getPlayerIdentitiesInfo")
  if not info then return end
  local ok, list = pcall(info, src)
  if not ok or type(list) ~= "table" then return end
  for _, id in ipairs(list) do
    if type(id) == "table" and id.type == "lsmp" and id.trusted == false then
      verifyWarned = true
      Characters.unverifiedSeen = true
      lsmp.warn("[RLX] players are not verified by LS:MP: a modified client can claim another account and its characters."
        .. " Set VerifyLsmpIntegrity=true in server.cfg (needs a Token, free on every plan) before opening the server.")
      return
    end
  end
end

-- Called by the client on arrival. Returns the list of characters.
function Characters.session(src)
  if Players[src] then return nil, "already loaded" end
  local lsmpId = lsmp.getPlayerLsmpId(src)
  local guest = lsmp.isPlayerGuest(src) ~= false or lsmpId == nil
  local name = lsmp.getPlayerName(src) or ("#" .. src)
  if guest and not Config.AllowGuests then
    lsmp.kickPlayer(src, L("guest_denied"))
    return nil, E("guest_denied")
  end
  if not guest then warnUnverified(src) end

  local s = { lsmpId = lsmpId, guest = guest, name = name, maxChars = Config.Multicharacter and Config.MaxCharacters or 1, chars = {} }
  if guest then
    GuestChars[src] = GuestChars[src] or {}
    for _, row in pairs(GuestChars[src]) do s.chars[#s.chars + 1] = summary(row) end
  else
    if not DB.waitReady(15000) then return nil, E("db_unavailable") end
    local t = lsmp.nowMs()
    local ok, err = DB.run("user_upsert", { lsmpId, name, t, t })
    if not ok then return nil, err end
    local user = DB.run("user_get", { lsmpId })
    if user and user[1] and Util.toInt(user[1].max_chars) then
      s.maxChars = Config.Multicharacter and Util.toInt(user[1].max_chars) or 1
    end
    local rows, err2 = DB.run("chars_list", { lsmpId })
    if not rows then return nil, err2 end
    for _, row in ipairs(rows) do
      local c = summary(row)
      c.photo = Characters.getPhoto(row.citizenid)
      s.chars[#s.chars + 1] = c
    end
  end
  Sessions[src] = s
  return {
    multichar = Config.Multicharacter,
    maxChars = s.maxChars,
    canDelete = Config.AllowCharacterDelete and Config.Multicharacter,
    guest = guest,
    chars = s.chars,
    identity = Config.Identity,
  }
end

---------------------------------------------------------------------------
-- Creation
---------------------------------------------------------------------------

-- After an rlx reload, the session of a player still on the selection
-- screen is lost: rebuild it.
local function sessionOf(src)
  if not Sessions[src] and not Players[src] and lsmp.playerExists(src) then Characters.session(src) end
  return Sessions[src]
end

function Characters.create(src, input)
  local s = sessionOf(src)
  if not s or Players[src] then return nil, "session" end
  if type(input) ~= "table" then return nil, "data expected" end
  if #s.chars >= s.maxChars then return nil, E("char_limit") end
  local firstname, lastname = Characters.cleanName(input.firstname), Characters.cleanName(input.lastname)
  if not firstname or not lastname then return nil, E("char_bad_name") end
  local dob = Characters.cleanDob(input.dob)
  if not dob then return nil, E("char_bad_dob") end
  local sex = (input.sex == "m" or input.sex == "f") and input.sex or nil
  if not sex then return nil, E("char_bad_sex") end
  local height = Util.toInt(input.height) or 175
  if height < Config.Identity.heightMin or height > Config.Identity.heightMax then return nil, E("char_bad_height") end

  local data, why = Hooks.run("createCharacter", {
    source = src, lsmpId = s.lsmpId, firstname = firstname, lastname = lastname, dob = dob, sex = sex, height = height,
  }, { "lsmpId" })
  if not data then return nil, E("char_refused", why or "?") end

  -- Slot: the first free one.
  local used = {}
  for _, c in ipairs(s.chars) do used[Util.toInt(c.slot) or 0] = true end
  local slot = 1
  while used[slot] do slot = slot + 1 end

  local accounts = {}
  for _, name in ipairs(Registry.accountOrder) do accounts[name] = Registry.accounts[name].starting end
  local inventory = {}
  for _, it in ipairs(Modules.on("inventory") and Config.StartingItems or {}) do
    if Registry.items[it.name] and (Util.toInt(it.count) or 0) > 0 then
      inventory[#inventory + 1] = { name = it.name, count = Util.toInt(it.count) }
    end
  end
  local metadata = Util.deepCopy(Config.DefaultMetadata)
  local t = lsmp.nowMs()

  local row = {
    slot = slot, firstname = data.firstname, lastname = data.lastname, dob = data.dob, sex = data.sex, height = data.height,
    accounts = accounts, job = Config.DefaultJob.name, job_grade = Config.DefaultJob.grade,
    gang = Config.DefaultGang.name, gang_grade = Config.DefaultGang.grade, duty = 0,
    inventory = inventory, metadata = metadata, skin = {}, position = nil, created = t, last_played = t,
  }
  -- A hook may have returned wrong values: check again.
  row.firstname = Characters.cleanName(row.firstname)
  row.lastname = Characters.cleanName(row.lastname)
  row.dob = Characters.cleanDob(row.dob)
  if not row.firstname or not row.lastname or not row.dob or (row.sex ~= "m" and row.sex ~= "f") then
    return nil, E("char_bad_name")
  end

  if s.guest then
    guestIds = guestIds + 1
    row.id = -guestIds
    row.citizenid = "GUEST" .. guestIds
    row.lsmp_id = 0
    GuestChars[src][row.id] = row
  else
    local cid = newCitizenId()
    if not cid then return nil, "invalid id" end
    row.citizenid = cid
    row.lsmp_id = s.lsmpId
    local res, err = DB.run("char_insert", {
      cid, s.lsmpId, slot, row.firstname, row.lastname, row.dob, row.sex, row.height,
      DB.encode(accounts), row.job, row.job_grade, row.gang, row.gang_grade, 0,
      DB.encode(lsmp.json.array(inventory)), DB.encode(metadata), "{}", "", t, t,
    })
    if not res then return nil, err end
    row.id = res.insertId
  end
  local sum = summary({
    id = row.id, slot = slot, citizenid = row.citizenid, firstname = row.firstname, lastname = row.lastname,
    dob = row.dob, sex = row.sex, height = row.height, job = row.job, job_grade = row.job_grade,
    accounts = DB.encode(accounts), last_played = t,
  })
  s.chars[#s.chars + 1] = sum
  lsmp.emit("rlx:characterCreated", src, row.id, row.citizenid)
  return sum
end

---------------------------------------------------------------------------
-- Choosing a character
---------------------------------------------------------------------------

-- [charId] = the xPlayer that speaks for this character: the last one loaded.
Characters.current = {}
-- [charId] = true while something waits for the database about this character: it is
-- being loaded, or changed while out of the game (server/offline.lua). One at a time.
Characters.loading = {}

-- Runs fn alone on this character, once its last save is in the database.
-- nil, "db_unavailable" after 15 s.
function Characters.alone(charId, fn, ...)
  local limit = lsmp.getTickCount() + 15000
  while Characters.loading[charId] or Characters.flushing[charId] do
    if lsmp.getTickCount() > limit then return nil, E("db_unavailable") end
    lsmp.wait(20)
  end
  Characters.loading[charId] = true
  local r
  if not PlayerByChar[charId] and not Store.settle("char", charId) then
    r = { n = 3, true, nil, E("db_unavailable") }
  else
    r = table.pack(pcall(fn, ...))
  end
  Characters.loading[charId] = nil
  if not r[1] then error(r[2], 0) end
  return table.unpack(r, 2, r.n)
end

local function loadRow(s, src, charId)
  if s.guest then
    local r = GuestChars[src] and GuestChars[src][charId]
    return r and Util.deepCopy(r) or nil
  end
  local rows, err = DB.run("char_get", { charId, s.lsmpId })
  if not rows then return nil, err end
  local row = rows[1]
  if not row then return nil end
  row.accounts = DB.decode(row.accounts, {})
  row.inventory = DB.decode(row.inventory, {})
  row.metadata = DB.decode(row.metadata, {})
  row.skin = DB.decode(row.skin, {})
  row.position = DB.decode(row.position, nil)
  return row
end

function Characters.select(src, charId)
  local s = sessionOf(src)
  if not s or Players[src] then return nil, "session" end
  charId = Util.toInt(charId)
  if not charId then return nil, E("char_not_found") end
  local data, why = Hooks.run("selectCharacter", { source = src, lsmpId = s.lsmpId, charId = charId }, { "lsmpId", "charId" })
  if not data then return nil, why end
  -- The same character already in game (another session of the account): refused.
  if PlayerByChar[charId] then return nil, E("already_connected") end
  -- Its last save (previous session) first.
  local P, err = Characters.alone(charId, function()
    local row, err = loadRow(s, src, charId)
    if not row then return nil, err or E("char_not_found") end
    if not lsmp.playerExists(src) then return nil, "player left" end
    if Players[src] or PlayerByChar[charId] then return nil, E("already_connected") end
    local P = Player.new(src, row, { lsmpId = s.lsmpId, guest = s.guest, name = s.name })
    Status.ensure(P)
    Players[src] = P
    PlayerByChar[P.charId] = src
    PlayerByCitizen[P.citizenid] = src
    return P
  end)
  if not P then return nil, err end
  P:updatePublicMeta()

  local pos = P.position
  local first = not Util.isVec(pos) or not Util.toNumber(pos.z)
  if first then pos = Config.Spawn else pos = { x = pos.x + 0.0, y = pos.y + 0.0, z = pos.z + 0.0, heading = Util.toNumber(Util.field(pos, "heading")) } end
  local model = Config.Models[P.sex] or Config.Models.m
  -- A resource can choose another spawn point (apartment, selector...).
  local sp = Hooks.run("spawn", { source = src, charId = P.charId, position = Util.deepCopy(pos), model = model, firstSpawn = first }, { "charId" })
  if sp and Util.isVec(sp.position) and Util.toNumber(sp.position.z) then
    pos = sp.position
  end
  if sp and (type(sp.model) == "string" or math.type(sp.model) == "integer") then model = sp.model end

  lsmp.log(("[RLX] %s (#%d) plays %s [%s]"):format(s.name, src, P:getName(), P.citizenid))
  lsmp.emit("rlx:playerLoaded", src, P.charId, P.citizenid)
  return {
    player = P:toClient(),
    shared = Registry.shared(),
    spawn = { x = pos.x + 0.0, y = pos.y + 0.0, z = pos.z + 0.0, heading = (Util.toNumber(Util.field(pos, "heading")) or 0) + 0.0 },
    model = model,
    skin = P:getSkin(),
    dead = Config.Death.persist and P:isDead() or false,
  }
end

---------------------------------------------------------------------------
-- Deletion
---------------------------------------------------------------------------

function Characters.delete(src, charId)
  local s = sessionOf(src)
  if not s or Players[src] then return nil, "session" end
  if not (Config.AllowCharacterDelete and Config.Multicharacter) then return nil, "disabled" end
  charId = Util.toInt(charId)
  local found
  for i, c in ipairs(s.chars) do if c.id == charId then found = i end end
  if not found then return nil, E("char_not_found") end
  if PlayerByChar[charId] then return nil, E("already_connected") end
  local data, why = Hooks.run("deleteCharacter", { source = src, lsmpId = s.lsmpId, charId = charId }, { "lsmpId", "charId" })
  if not data then return nil, why end
  if s.guest then
    GuestChars[src][charId] = nil
  else
    local res, err = DB.run("char_delete", { charId, s.lsmpId })
    if not res then return nil, err end
  end
  table.remove(s.chars, found)
  lsmp.emit("rlx:characterDeleted", src, charId)
  return true
end

---------------------------------------------------------------------------
-- End of a character's game (disconnection, character switch)
---------------------------------------------------------------------------

-- Characters being written one last time: not reloaded before that.
Characters.flushing = {}

function Characters.unload(src, reason)
  local P = Players[src]
  if not P then return false end
  -- Everything that depends on the player number happens right away: LS:MP may
  -- give it to someone else while we save.
  local c = P:getCoords()
  if c then P.position = c end
  -- Last moment to write on the character (RLX.On("playerUnloading")): the
  -- listeners of the other resources run now, before the save.
  pcall(lsmp.emit, "rlx:playerUnloading", src, reason or "logout")
  P.detached = true
  Players[src] = nil
  PlayerByChar[P.charId] = nil
  PlayerByCitizen[P.citizenid] = nil
  -- A guest keeps their character while connected.
  if P.guest and GuestChars[src] and GuestChars[src][P.charId] then
    local row = GuestChars[src][P.charId]
    row.accounts, row.inventory, row.metadata = P.accounts, P:rawInventory(), P.metadata
    row.job, row.job_grade, row.gang, row.gang_grade = P.job, P.jobGrade, P.gang, P.gangGrade
    row.position = P.position
  end
  if lsmp.playerExists(src) then P:clearPublicMeta() end
  lsmp.emit("rlx:playerLogout", src, P.charId, P.citizenid, reason or "logout")
  Characters.flushing[P.charId] = true
  -- The database does not answer: the save stays in the journal, and the character is
  -- not loaded again before it is written (Characters.alone).
  P:flush()
  Characters.flushing[P.charId] = nil
  return true
end

-- Back to the selection screen.
function Characters.logout(src)
  if not Config.Multicharacter then return false, E("logout_disabled") end
  if not Players[src] then return false end
  local hooked, why = Hooks.run("logout", { source = src })
  if not hooked then return false, why or E("refused") end
  Characters.unload(src, "logout")
  -- The list may have changed (money, job): read it again.
  local session = Characters.session(src)
  lsmp.emitClient(src, "rlx:logout", session)
  return true
end

---------------------------------------------------------------------------
-- Hot reload of rlx (LS:MP development mode)
---------------------------------------------------------------------------

-- Before stopping: who was playing which character. The player stays connected and
-- their ped in game: on restart, their character is reloaded from the database
-- (saved just before) without respawning.
function Characters.rememberForResume()
  local list = {}
  for src, P in pairs(Players) do
    if not P.guest and P.lsmpId then
      list[tostring(src)] = { charId = P.charId, lsmpId = tostring(P.lsmpId) }
    end
  end
  if next(list) then
    lsmp.storage.set("resume", { at = lsmp.nowMs(), players = list })
    pcall(lsmp.storage.flush)
  end
  return list
end

Characters.resuming = false

function Characters.resume(src, charId)
  if Players[src] then return { player = Players[src]:toClient(), shared = Registry.shared() } end
  local s = sessionOf(src)
  if not s or s.guest then return nil, "session" end
  local P, err = Characters.alone(charId, function()
    local row, err = loadRow(s, src, charId)
    if not row then return nil, err or E("char_not_found") end
    if not lsmp.playerExists(src) or Players[src] then return nil, "player left" end
    local P = Player.new(src, row, { lsmpId = s.lsmpId, guest = s.guest, name = s.name })
    Status.ensure(P)
    Players[src] = P
    PlayerByChar[P.charId] = src
    PlayerByCitizen[P.citizenid] = src
    return P
  end)
  if not P then return nil, err end
  P:updatePublicMeta()
  lsmp.log(("[RLX] %s (#%d) resumes %s [%s] after a reload"):format(s.name, src, P:getName(), P.citizenid))
  lsmp.emit("rlx:playerLoaded", src, P.charId, P.citizenid)
  lsmp.emit("rlx:playerResumed", src, P.charId, P.citizenid)
  local data = { player = P:toClient(), shared = Registry.shared() }
  lsmp.emitClient(src, "rlx:resumed", data)
  return data
end

-- At start: resumes the players noted before the stop. The other connected
-- players (selection screen, guests) go back to it.
function Characters.resumeAll()
  local saved = lsmp.storage.get("resume")
  if saved ~= nil then lsmp.storage.delete("resume") end
  local players = lsmp.getPlayers()
  if #players == 0 then return 0 end
  Characters.resuming = true
  local list = type(saved) == "table" and type(saved.players) == "table" and saved.players or {}
  -- A note that is too old (server stopped abruptly then restarted) is ignored.
  if type(saved) == "table" and Util.toInt(saved.at) and lsmp.nowMs() - saved.at > 10 * 60000 then list = {} end
  local n = 0
  for _, src in ipairs(players) do
    local r = list[tostring(src)]
    local ok = false
    if r and tostring(lsmp.getPlayerLsmpId(src)) == r.lsmpId then
      ok = Characters.resume(src, Util.toInt(r.charId)) ~= nil
    end
    if ok then
      n = n + 1
    elseif not Players[src] then
      local session = Characters.session(src)
      if session then lsmp.emitClient(src, "rlx:logout", session) end
    end
  end
  Characters.resuming = false
  if n > 0 then lsmp.log("[RLX] reload: " .. n .. " player(s) resumed in game") end
  return n
end

function Characters.forget(src)
  Sessions[src] = nil
  GuestChars[src] = nil
end
