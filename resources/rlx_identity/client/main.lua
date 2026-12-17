-- RLX Identity: character choice, creation and deletion screen.
--
-- Uses only RLX's public API: exactly what your own
-- screen would do. The core sends the session through "rlx:characterSelection";
-- we answer with RLX.SelectCharacter / RLX.CreateCharacter / RLX.DeleteCharacter.

if lsmp.gameType() ~= "MP" then return end

local PAGE_URL = "rsc://rlx_identity/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 60 }), PAGE_URL)
local session, open = nil, false

page:on("load", function()
  local lang = RLX.GetLocale() or "en"
  page:emit("init", { texts = Locales[lang] or Locales.en, brand = IdentityConfig.brand, lang = lang })
end)
page:on("log", function(text) lsmp.log("[page] " .. tostring(text)) end)

local function show()
  open = true
  page:emit("show", session)
  page:setFocus(true)
end

local function hide()
  open = false
  page:emit("hide")
  page:setFocus(false)
end

-- The player forcibly took control back (Ctrl+Alt+Backspace): they must
-- still choose a character, so it reopens.
page:on("focusLost", function()
  if open then
    lsmp.wait(300)
    if open then show() end
  end
end)

page:on("select", function(id)
  local res = RLX.SelectCharacter(id)
  if res and res.ok then hide() end
  return res or { ok = false }
end)

page:on("create", function(input) return RLX.CreateCharacter(input) or { ok = false } end)
page:on("delete", function(id) return RLX.DeleteCharacter(id) or { ok = false } end)

lsmp.on("rlx:characterSelection", function(s)
  session = s
  show()
end)

lsmp.on("rlx:playerLoaded", function() if open then hide() end end)

RLX.RegisterProvider("characters")
