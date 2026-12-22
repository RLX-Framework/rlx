-- RLX Skin: appearance editor (heritage, face, hair, facial hair,
-- makeup, eyes, clothes, accessories).
--
-- Core "skin" contract:
--   * "rlx:applySkin" (skin, sex): on spawn, the ped is dressed;
--   * "rlx:skin:open" (opts) -> saved appearance | nil (cancelled):
--     opens the editor (opts.categories to limit it, e.g. { "clothes", "props" }).
-- Other resources: client-side RLX.OpenSkinMenu(opts), or
-- server-side RLX.OpenSkinMenu(source, opts) (clothing store...).

if lsmp.gameType() ~= "MP" then return end

local PAGE_URL = "rsc://rlx_skin/index.html"
-- RLX.KeepPage: loaded again if its process stays down, hidden during a film.
local page = RLX.KeepPage(lsmp.createBrowser(PAGE_URL, { visible = true, focus = false, zIndex = 55 }), PAGE_URL)
local current = nil  -- worn appearance (saved)
local sex = "m"
local editing = nil  -- { skin, original, done, result }
local cam = nil

page:on("load", function()
  local lang = RLX.GetLocale() or "en"
  page:emit("init", { texts = Locales[lang] or Locales.en })
end)
page:on("log", function(text) lsmp.log("[page] " .. tostring(text)) end)

---------------------------------------------------------------------------
-- Camera
---------------------------------------------------------------------------

local function camera(kind)
  local ped = playerPedId()
  local c = SkinConfig.cameras[kind] or SkinConfig.cameras.body
  local pos = getOffsetFromEntityInWorldCoords(ped, 0.0, c.distance, c.height)
  local target = getOffsetFromEntityInWorldCoords(ped, 0.0, 0.0, c.height)
  if not cam then
    cam = createCam("DEFAULT_SCRIPTED_CAMERA", true)
    setCamFov(cam, 45.0)
    setCamActive(cam, true)
    renderScriptCams(true, true, 400, true, true)
  end
  setCamCoord(cam, pos.x, pos.y, pos.z)
  pointCamAtCoord(cam, target.x, target.y, target.z)
end

local function closeCamera()
  if not cam then return end
  renderScriptCams(false, true, 400, true, true)
  destroyCam(cam, false)
  cam = nil
end

---------------------------------------------------------------------------
-- Editor
---------------------------------------------------------------------------

local function finish(result)
  if not editing then return end
  local e = editing
  editing = nil
  page:emit("close")
  page:setFocus(false)
  closeCamera()
  local ped = playerPedId()
  freezeEntityPosition(ped, false)
  if not result then Skin.apply(ped, e.original) end
  e.result, e.done = result, true
end

local function open(opts)
  if editing then return nil end
  if not RLX.IsPlayerLoaded() then return nil end
  opts = type(opts) == "table" and opts or {}
  local ped = playerPedId()
  local skin = Skin.clean(ped, current, sex)
  local e = { skin = skin, original = Skin.copy(skin) }
  editing = e
  clearPedTasksImmediately(ped)
  freezeEntityPosition(ped, true)
  Skin.apply(ped, skin)
  camera("body")
  page:emit("open", skin, Skin.limits(ped, skin), { categories = opts.categories, canCancel = opts.canCancel ~= false })
  page:setFocus(true)
  while not e.done do lsmp.wait(50) end
  if e.result and opts.save ~= false then
    -- Each piece with its clothing collection: the skin survives packs added later.
    e.result = RLX.StampClothes(e.result) or e.result
    local ok = RLX.SaveSkin(e.result)
    if ok then current = e.result end
  end
  return e.result
end

page:on("set", function(path, value)
  if not editing then return nil end
  local ped = playerPedId()
  if not Skin.set(ped, editing.skin, path, value) then return nil end
  return { skin = editing.skin, limits = Skin.limits(ped, editing.skin) }
end)

page:on("camera", function(kind) if editing then camera(kind) end end)
page:on("rotate", function(deg)
  if not editing then return end
  local ped = playerPedId()
  setEntityHeading(ped, (getEntityHeading(ped) + (tonumber(deg) or 0)) % 360)
end)
page:on("save", function() if editing then finish(editing.skin) end end)
page:on("cancel", function() if editing then finish(nil) end end)
page:on("focusLost", function()
  -- The player took control back: give them the editor again.
  if editing then lsmp.wait(300); if editing then page:setFocus(true) end end
end)

lsmp.onCall("rlx:skin:open", function(opts) return open(opts) end)

---------------------------------------------------------------------------
-- On spawn
---------------------------------------------------------------------------

lsmp.on("rlx:applySkin", function(skin, s)
  sex = s == "f" and "f" or "m"
  local ped = playerPedId()
  local empty = type(skin) ~= "table" or next(skin) == nil or skin.headBlend == nil
  current = Skin.clean(ped, skin, sex)
  Skin.apply(ped, current)
  if empty and SkinConfig.openOnFirstSpawn then
    lsmp.wait(1000)
    -- First run: the player cannot cancel, they must save.
    open({ categories = SkinConfig.firstSpawnCategories, canCancel = false })
  end
end)

-- Another ped wearing a character's appearance (a character asleep, a clone
-- for a cutscene): the core sends its handle (local event "rlx:applySkinTo").
lsmp.on("rlx:applySkinTo", function(handle, skin, s)
  if not handle or handle == 0 or type(skin) ~= "table" then return end
  local okE, exists = pcall(function() return doesEntityExist(handle) end)
  if not okE or not exists then return end
  Skin.apply(handle, Skin.clean(handle, skin, s == "f" and "f" or "m"))
end)

lsmp.on("rlx:playerLogout", function() finish(nil); current = nil end)
lsmp.on("rlx:dead", function() finish(nil) end)

RLX.RegisterProvider("skin")
