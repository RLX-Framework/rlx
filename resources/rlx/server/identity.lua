-- RLX: the identity of items. Every stack has a number of its own (id) and an
-- origin (o): which resource created it, when, and the stack it was split
-- from. Both follow it everywhere: given, stored, dropped, taken back.
--
-- The core knows who holds each number. The same number showing up a second time,
-- somewhere else, is a copy: it is refused, and said (log, event
-- "rlx:duplicateItem").
--
-- The life of "unique" items (weapons, phones, keys, papers...) is written down
-- in rlx_item_history: created, moved, removed, by which resource, from whom to whom.
--
--   RLX.GetItemHistory(uid[, limit])   RLX.FindItem(uid)
--   in the window and in every item RLX gives: item.uid, item.origin = { by, at, from }
--   console: rlx item <uid>, rlx items check

Identity = {
  holders = {},   -- [id] = holder ("KZQRJWBX" a citizenid, "stash:trunk:12ABC345")
  held = {},      -- [holder] = { [id] = true }
  moving = setmetatable({}, { __mode = "k" }), -- [coroutine] = what a move has in hand
}

DB.SCHEMA[#DB.SCHEMA + 1] = [[CREATE TABLE IF NOT EXISTS rlx_item_history (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    uid VARCHAR(24) NOT NULL,
    item VARCHAR(64) NOT NULL,
    action VARCHAR(12) NOT NULL,
    holder_from VARCHAR(110) NOT NULL DEFAULT '',
    holder_to VARCHAR(110) NOT NULL DEFAULT '',
    resource VARCHAR(64) NOT NULL DEFAULT '',
    created BIGINT NOT NULL,
    KEY by_uid (uid, id),
    KEY by_date (created)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]

DB.SQL.item_log = "INSERT INTO rlx_item_history (uid, item, action, holder_from, holder_to, resource, created) VALUES (?, ?, ?, ?, ?, ?, ?)"
DB.SQL.item_history = "SELECT item, action, holder_from, holder_to, resource, created FROM rlx_item_history WHERE uid = ? ORDER BY id DESC LIMIT ?"
DB.SQL.item_prune = "DELETE FROM rlx_item_history WHERE created < ?"
DB.SQL.item_in_chars = "SELECT citizenid, firstname, lastname FROM rlx_characters WHERE deleted = 0 AND inventory LIKE ? LIMIT 5"
DB.SQL.item_in_stashes = "SELECT id FROM rlx_stashes WHERE items LIKE ? LIMIT 5"
DB.SQL.items_chars_page = "SELECT id, citizenid, inventory FROM rlx_characters WHERE deleted = 0 AND id > ? ORDER BY id LIMIT 200"
DB.SQL.items_stashes_page = "SELECT id, items FROM rlx_stashes WHERE id > ? ORDER BY id LIMIT 200"

local function cfg() return Config.ItemIdentity or {} end

-- The resource behind the change going on ("rlx" for a player's own action).
API = { fns = {} } -- filled by server/api.lua
API.callers = setmetatable({}, { __mode = "k" })
function API.by()
  local co = coroutine.running()
  return co and API.callers[co] or "rlx"
end

function Identity.newId()
  return (lsmp.randomBytes(8):gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end

local function hold(id, holder)
  local old = Identity.holders[id]
  if old and old ~= holder and Identity.held[old] then Identity.held[old][id] = nil end
  Identity.holders[id] = holder
  if holder then
    local set = Identity.held[holder] or {}
    set[id] = true
    Identity.held[holder] = set
  end
end

local function logged(name)
  local mode = cfg().history
  if mode == false then return false end
  if mode == "all" then return true end
  local def = Registry.items[name]
  return def ~= nil and def.unique == true
end

local function write(id, name, action, from, to)
  if not id or not logged(name) then return end
  Store.push("item_log", { id, tostring(name):sub(1, 64), action, tostring(from or ""):sub(1, 110), tostring(to or ""):sub(1, 110), API.by():sub(1, 64), lsmp.nowMs() })
end

---------------------------------------------------------------------------
-- A move: what leaves somewhere keeps its identity where it arrives.
---------------------------------------------------------------------------

-- Everything fn takes away (removeItem, Stashes.remove...) and adds again is the
-- same thing. Nothing is saved while it runs: never one half without the other.
function Identity.carry(fn, ...)
  local mine = Identity.open()
  Store.held = Store.held + 1
  local r = table.pack(pcall(fn, ...))
  Store.held = Store.held - 1
  Identity.close(mine)
  if not r[1] then error(r[2], 0) end
  return table.unpack(r, 2, r.n)
end

-- The two ends of a move (nil when it is part of a bigger one: that one ends it).
function Identity.open()
  local co = coroutine.running() or "main"
  if Identity.moving[co] then return nil end
  Identity.moving[co] = {}
  return co
end
-- cancelled: everything was put back, nothing to write down.
function Identity.close(co, cancelled)
  if not co then return end
  local list = Identity.moving[co] or {}
  Identity.moving[co] = nil
  if cancelled then return end
  for _, t in ipairs(list) do
    if t.whole and t.left > 0 then write(t.id, t.name, "removed", t.from, nil) end
  end
end

local function hand() return Identity.moving[coroutine.running() or "main"] end

-- `count` of this stack goes away (count == what it had: the whole stack).
function Identity.taken(stack, count, whole, holder)
  if whole and stack.id then hold(stack.id, nil) end
  local h = hand()
  if h then
    h[#h + 1] = { id = stack.id, o = stack.o, name = stack.name, metadata = stack.metadata, count = count, left = count, whole = whole, from = holder }
  elseif whole then
    write(stack.id, stack.name, "removed", holder, nil)
  end
end

-- What a move has in hand for this item: used up, first come first served.
local function claim(name, metadata, count)
  local h, first = hand(), nil
  if not h then return nil end
  for _, t in ipairs(h) do
    if t.left > 0 and t.name == name and Util.equals(t.metadata, metadata) then
      local n = math.min(t.left, count)
      if not first then first = { t = t, same = t.whole and t.left == t.count and n == t.count and n == count } end
      t.left = t.left - n
      count = count - n
      if count <= 0 then break end
    end
  end
  return first
end

-- A new stack at `holder`: the identity of what was in hand, or a new one.
function Identity.born(stack, holder)
  local got = claim(stack.name, stack.metadata, stack.count)
  if got and got.same and got.t.id and not Identity.holders[got.t.id] then
    stack.id, stack.o = got.t.id, got.t.o
    write(stack.id, stack.name, "moved", got.t.from, holder)
  else
    stack.id = Identity.newId()
    if got then
      local o = got.t.o or {}
      stack.o = { by = o.by, at = o.at, of = got.t.id }
    else
      stack.o = { by = API.by(), at = lsmp.nowMs() }
      write(stack.id, stack.name, "created", nil, holder)
    end
  end
  hold(stack.id, holder)
  return stack
end

-- Added to a stack already there: the identity of that one stays.
function Identity.merged(name, metadata, count) claim(name, metadata, count) end

function Identity.split(from, stack, holder)
  local o = from.o or {}
  stack.id, stack.o = Identity.newId(), { by = o.by, at = o.at, of = from.id }
  hold(stack.id, holder)
  return stack
end

-- A stack that ends (merged into another, cleared).
function Identity.gone(stack, holder, silent)
  if not stack.id then return end
  if Identity.holders[stack.id] == holder then hold(stack.id, nil) end
  if not silent then write(stack.id, stack.name, "removed", holder, nil) end
end

---------------------------------------------------------------------------
-- Loading
---------------------------------------------------------------------------

-- The stacks a holder comes with. Numbers are given to those of an older
-- RLX; a number held by someone else is a copy: refused. Returns the
-- stacks kept, and true if something changed.
function Identity.load(stacks, holder)
  for id in pairs(Identity.held[holder] or {}) do
    if Identity.holders[id] == holder then Identity.holders[id] = nil end
  end
  Identity.held[holder] = nil
  local out, changed = {}, false
  for _, st in ipairs(stacks) do
    if type(st.id) ~= "string" or not st.id:match("^%x+$") or #st.id > 24 then
      st.id, st.o, changed = Identity.newId(), { at = lsmp.nowMs() }, true
    end
    if type(st.o) ~= "table" then st.o = {} end
    local other = Identity.holders[st.id]
    if other and cfg().refuseDuplicates ~= false then
      changed = true
      Identity.refuse(st, holder, other)
    else
      if other then st.id = Identity.newId(); changed = true end
      hold(st.id, holder)
      out[#out + 1] = st
    end
  end
  return out, changed
end

function Identity.refuse(st, holder, other)
  local ok, text = pcall(lsmp.json.encode, { name = st.name, count = st.count, metadata = st.metadata })
  lsmp.warn(("[RLX] copied item refused: %s x%d (%s) of %s is already at %s. What was refused: %s")
    :format(st.name, st.count or 1, st.id, holder, other, ok and text or "?"))
  Store.push("item_log", { st.id, st.name:sub(1, 64), "refused", holder:sub(1, 110), other:sub(1, 110), "rlx", lsmp.nowMs() })
  if Logs and Logs.write then
    pcall(Logs.write, "items", L("log_item_copy"), ("%dx %s (%s): %s / %s"):format(st.count or 1, st.name, st.id, holder, other), "warn")
  end
  lsmp.emit("rlx:duplicateItem", st.id, st.name, st.count, holder, other)
end

---------------------------------------------------------------------------
-- Asking
---------------------------------------------------------------------------

local function validUid(uid) return type(uid) == "string" and #uid <= 24 and uid:match("^%x+$") ~= nil end

local function describe(holder)
  local stash = holder:match("^stash:(.+)$")
  if stash then return { holder = holder, kind = "stash", stash = stash } end
  local src = PlayerByCitizen[holder]
  return { holder = holder, kind = "character", citizenid = holder, source = src, name = src and Players[src] and Players[src]:getName() or nil }
end

-- Where is this item now? { holder, kind = "character" | "stash", citizenid, name, source | stash } or nil.
function Identity.find(uid)
  if not validUid(uid) then return nil, "item number expected" end
  if Identity.holders[uid] then return describe(Identity.holders[uid]) end
  if not DB.waitReady(15000) then return nil, E("db_unavailable") end
  local like = '%"id":"' .. uid .. '"%'
  local rows = DB.run("item_in_chars", { like })
  if rows and rows[1] then
    local d = describe(rows[1].citizenid)
    d.name = d.name or (rows[1].firstname .. " " .. rows[1].lastname)
    return d
  end
  rows = DB.run("item_in_stashes", { like })
  if rows and rows[1] then return describe("stash:" .. rows[1].id) end
  return nil
end

-- The life of an item, latest first: { { action, item, from, to, resource, time } }.
function Identity.history(uid, limit)
  if not validUid(uid) then return nil, "item number expected" end
  if not DB.waitReady(15000) then return nil, E("db_unavailable") end
  Store.commit()
  local rows, err = DB.run("item_history", { uid, Util.clamp(Util.toInt(limit) or 20, 1, 200) })
  if not rows then return nil, err end
  local out = {}
  for i, r in ipairs(rows) do
    out[i] = { action = r.action, item = r.item, from = r.holder_from ~= "" and r.holder_from or nil, to = r.holder_to ~= "" and r.holder_to or nil,
      resource = r.resource, time = Util.toInt(r.created) }
  end
  return out
end

-- Every inventory and stash of the database: numbers and weapon serials held twice.
-- Returns { stacks, copies = { { what = "id" | "serial", value, item, holders } } }.
function Identity.check()
  if not DB.waitReady(15000) then return nil, E("db_unavailable") end
  Store.commit()
  local seen, stacks = { id = {}, serial = {} }, 0
  local function note(what, value, st, holder)
    local e = seen[what][value]
    if not e then e = { what = what, value = value, item = st.name, holders = {} }; seen[what][value] = e end
    e.holders[#e.holders + 1] = holder
  end
  local function read(list, holder)
    for _, st in ipairs(DB.decode(list, {}) or {}) do
      if type(st) == "table" and type(st.name) == "string" then
        stacks = stacks + 1
        if type(st.id) == "string" then note("id", st.id, st, holder) end
        local serial = type(st.metadata) == "table" and st.metadata.serial
        if type(serial) == "string" then note("serial", serial, st, holder) end
      end
    end
  end
  local last = 0
  while true do
    local rows, err = DB.run("items_chars_page", { last })
    if not rows then return nil, err end
    for _, r in ipairs(rows) do read(r.inventory, r.citizenid); last = r.id end
    if #rows < 200 then break end
  end
  last = ""
  while true do
    local rows, err = DB.run("items_stashes_page", { last })
    if not rows then return nil, err end
    for _, r in ipairs(rows) do read(r.items, "stash:" .. r.id); last = r.id end
    if #rows < 200 then break end
  end
  local copies = {}
  for _, set in pairs(seen) do for _, e in pairs(set) do if #e.holders > 1 then copies[#copies + 1] = e end end end
  table.sort(copies, function(a, b) return a.item .. a.value < b.item .. b.value end)
  return { stacks = stacks, copies = copies }
end

function Identity.init()
  local days = Util.toInt(cfg().keepDays) or 60
  if days > 0 then DB.run("item_prune", { lsmp.nowMs() - days * 86400000 }) end
end
