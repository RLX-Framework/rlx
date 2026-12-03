-- RLX Emotes (server): the chosen walk style is kept with the character.

local valid = {}
for _, w in ipairs(WalkStyles) do valid[w.name] = true end

lsmp.onCall("rlx_emotes:walk", function(source, name)
  local x = RLX.GetPlayer(source)
  if not x then return false end
  if name ~= nil and not valid[name] then return false end
  x.setMeta("walk", name)
  return true
end)
