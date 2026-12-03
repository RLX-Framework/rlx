-- RLX (server): asking a player something, without stopping their game. A card
-- shows up (title, text, time left); the player accepts or refuses with two
-- keys (actions requestAccept / requestDeny, Y / N by default,
-- changeable in the game's key settings). For: giving keys, an invitation to a
-- gang or a company, a trade, being carried, a duel, a taxi fare...
--
--   local answer = RLX.RequestPlayer(target, { title = "Car keys", text = "John gives you his keys.",
--     icon = "key", timeout = 15 })   -- true (accepted), false (refused), nil (no answer, left)
--
-- One card at a time per player: the next ones wait their turn (5 at most).

Requests = { pending = {}, queue = {}, auto = 0 }

local function nextOf(target)
  local q = Requests.queue[target]
  return q and q[1] or nil
end

function Requests.ask(target, def)
  target = Util.toInt(target)
  if not target or not Players[target] then return nil, "player not loaded" end
  if type(def) ~= "table" then def = { text = tostring(def or "") } end
  local q = Requests.queue[target] or {}
  Requests.queue[target] = q
  if #q >= 5 then return nil, "too many requests waiting" end
  Requests.auto = Requests.auto + 1
  local r = { id = Requests.auto, target = target, answer = nil, done = false,
    title = tostring(def.title or ""):sub(1, 60), text = tostring(def.text or ""):sub(1, 240),
    icon = type(def.icon) == "string" and def.icon or "user", timeout = Util.clamp(Util.toInt(def.timeout) or 15, 3, 120) }
  q[#q + 1] = r
  -- The card shown says how many wait behind it.
  if #q > 1 and lsmp.playerExists(target) then lsmp.emitClient(target, "rlx:requestWaiting", #q - 1) end
  -- Waits for its turn, then for the answer.
  while nextOf(target) ~= r and Players[target] do lsmp.wait(100) end
  if not Players[target] then return nil end
  Requests.pending[r.id] = r
  lsmp.emitClient(target, "rlx:request", { id = r.id, title = r.title, text = r.text, icon = r.icon, timeout = r.timeout, waiting = #q - 1 })
  local untilAt = lsmp.nowMs() + r.timeout * 1000
  while not r.done and lsmp.nowMs() < untilAt and Players[target] do lsmp.wait(100) end
  Requests.pending[r.id] = nil
  table.remove(q, 1)
  if #q == 0 then Requests.queue[target] = nil end
  if not r.done and lsmp.playerExists(target) then lsmp.emitClient(target, "rlx:requestClose", r.id) end
  return r.answer
end

lsmp.onClient("rlx:requestAnswer", function(source, id, yes)
  local r = Requests.pending[Util.toInt(id) or -1]
  if not r or r.target ~= source or r.done then return end
  r.done, r.answer = true, yes == true
end)

lsmp.on("playerLeave", function(src) Requests.queue[src] = nil end)
