-- RLX: papers as items (documents module, Config.Documents).
--
-- The ID card (id_card), a card for each license (license_card) and the
-- registration papers of each owned vehicle (vehicle_papers). Each copy carries
-- its holder and what it proves: shown by someone else (stolen, lent), it still
-- shows its holder. A license card follows the license: given with it, taken
-- back when it is revoked; shown after a revocation, it says so.
--   RLX.IssueIdCard(source)                RLX.IssueLicenseCard(source, license)
--   RLX.IssueVehiclePapers(source, plate)  RLX.GetDocumentCard(metadata) -> the card to show (RLX.ShowCard)
-- rlx_basics shows them (use the item) and runs the city hall (new papers).

Documents = {}

local function enabled() return Modules.on("documents") end
local cfg = function() return Config.Documents or {} end

local function fmtDate(ms)
  return ms and os.date("%d/%m/%Y", math.floor(ms / 1000)) or "?"
end

-- What every paper says about its holder (kept in the copy itself).
local function holderOf(P)
  return { holder = P.citizenid, name = P:getName(), dob = P.dob, sex = P.sex, height = P.height }
end

function Documents.idCard(src)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  do
    local hooked, why = Hooks.run("issueDocument", { source = P.source, kind = "id" }, { "kind" })
    if not hooked then return false, why or E("refused") end
  end
  local md = holderOf(P)
  md.kind = "id"
  md.label = L("doc_id_label", P:getName())
  md.info = { { L("doc_born"), P.dob or "?" }, { L("doc_citizen"), P.citizenid } }
  return P:addItem("id_card", 1, md)
end

function Documents.licenseCard(src, license)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  local label = Registry.licenses[license]
  if not label then return false, "unknown license: " .. tostring(license) end
  do
    local hooked, why = Hooks.run("issueDocument", { source = P.source, kind = "license", license = license }, { "kind" })
    if not hooked then return false, why or E("refused") end
  end
  local since = type(P.metadata.licenses) == "table" and P.metadata.licenses[license] or nil
  local md = holderOf(P)
  md.kind, md.license, md.since = "license", license, since
  md.label = L("doc_license_label", label, P:getName())
  md.info = { { L("doc_holder"), P:getName() }, { L("doc_since"), fmtDate(since) } }
  return P:addItem("license_card", 1, md)
end

function Documents.vehiclePapers(src, plate)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  local v = Vehicles.get(Vehicles.cleanPlate(plate) or "")
  if not v then return false, "unknown vehicle" end
  do
    local hooked, why = Hooks.run("issueDocument", { source = P.source, kind = "vehicle", plate = v.plate }, { "kind" })
    if not hooked then return false, why or E("refused") end
  end
  local model = v.model and (v.model:sub(1, 1):upper() .. v.model:sub(2)) or "?"
  local md = { kind = "vehicle", plate = v.plate, model = model, holder = v.owner }
  local owner = v.owner == P.citizenid and P:getName() or nil
  if not owner then
    local c = Offline.getCharacter(v.owner)
    owner = c and (c.firstname .. " " .. c.lastname) or v.owner
  end
  md.name = owner
  md.label = L("doc_papers_label", v.plate)
  md.info = { { L("doc_vehicle"), model }, { L("doc_plate"), v.plate }, { L("doc_owner"), owner } }
  return P:addItem("vehicle_papers", 1, md)
end

-- A job badge (police, EMS...): the job and grade of its holder when it is made.
function Documents.badge(src)
  local P = Players[Util.toInt(src) or -1]
  if not P then return false, E("cmd_not_loaded") end
  do
    local hooked, why = Hooks.run("issueDocument", { source = P.source, kind = "badge" }, { "kind" })
    if not hooked then return false, why or E("refused") end
  end
  local job = Registry.jobs[P.job]
  local grade = job and job.grades[P.jobGrade]
  local md = holderOf(P)
  md.kind, md.job = "badge", P.job
  md.jobLabel = job and job.label or P.job
  md.grade = grade and grade.label or tostring(P.jobGrade)
  md.label = L("doc_badge_label", md.jobLabel, P:getName())
  md.info = { { L("doc_holder"), P:getName() }, { L("doc_grade"), md.grade } }
  return P:addItem("badge", 1, md)
end

-- The card to show (RLX.ShowCard) for a copy's metadata.
function Documents.card(md)
  if type(md) ~= "table" or not md.holder then return nil end
  local photo = md.kind ~= "vehicle" and Characters.getPhoto and Characters.getPhoto(md.holder) or nil
  if md.kind == "badge" then
    -- Still in the job? The badge says so.
    local active = false
    local src = PlayerByCitizen[md.holder]
    if src and Players[src] then active = Players[src].job == md.job end
    return { title = md.name, subtitle = md.jobLabel, photo = photo, duration = 8000, fields = {
      { label = L("doc_grade"), value = md.grade or "?" },
      { label = L("doc_citizen"), value = md.holder },
      { label = L("doc_status"), value = active and L("doc_valid") or L("doc_revoked") },
    } }
  end
  if md.kind == "license" then
    local label = Registry.licenses[md.license] or md.license
    -- Revoked since: the card says so (the holder in game, or not).
    local valid = true
    local src = PlayerByCitizen[md.holder]
    if src and Players[src] then valid = Players[src]:hasLicense(md.license) end
    return { title = md.name, subtitle = label, photo = photo, duration = 8000, fields = {
      { label = L("doc_born"), value = md.dob or "?" },
      { label = L("doc_since"), value = fmtDate(md.since) },
      { label = L("doc_status"), value = valid and L("doc_valid") or L("doc_revoked") },
    } }
  elseif md.kind == "vehicle" then
    return { title = md.plate, subtitle = L("doc_papers"), duration = 8000, fields = {
      { label = L("doc_vehicle"), value = md.model or "?" },
      { label = L("doc_owner"), value = md.name or "?" },
    } }
  end
  return { title = md.name, subtitle = L("doc_id"), photo = photo, duration = 8000, fields = {
    { label = L("doc_born"), value = md.dob or "?" },
    { label = L("doc_sex"), value = md.sex == "f" and L("doc_female") or L("doc_male") },
    { label = L("doc_height"), value = tostring(md.height or "?") .. " cm" },
    { label = L("doc_citizen"), value = md.holder },
  } }
end

local function hasCopy(P, item, test)
  for _, st in ipairs(P.inventory) do
    if st.name == item and type(st.metadata) == "table" and test(st.metadata) then return true end
  end
  return false
end

-- A license given: its card; revoked: the cards of it the holder carries go.
lsmp.on("rlx:licenseAdded", function(src, license)
  if not enabled() or cfg().licenseCards == false then return end
  local P = Players[src]
  if P and not hasCopy(P, "license_card", function(m) return m.license == license and m.holder == P.citizenid end) then
    Documents.licenseCard(src, license)
  end
end)
lsmp.on("rlx:licenseRemoved", function(src, license)
  if not enabled() then return end
  local P = Players[src]
  if not P then return end
  for i = #P.inventory, 1, -1 do
    local st = P.inventory[i]
    if st.name == "license_card" and type(st.metadata) == "table" and st.metadata.license == license and st.metadata.holder == P.citizenid then
      P:removeItem("license_card", 1, i)
    end
  end
end)

-- A vehicle bought (added for a player in game): its papers.
lsmp.on("rlx:vehicleAdded", function(plate, citizenid)
  if not enabled() or cfg().vehiclePapers == false then return end
  local src = citizenid and PlayerByCitizen[citizenid]
  if src and Players[src] then lsmp.createThread(function() Documents.vehiclePapers(src, plate) end) end
end)

-- A blank ID card (no metadata: a starting item, an older RLX) becomes the card
-- of the player who receives it, whenever it arrives.
local function plainIdCards(P)
  local out = {}
  for i, st in ipairs(P.inventory) do
    if st.name == "id_card" and (type(st.metadata) ~= "table" or next(st.metadata) == nil) then out[#out + 1] = i end
  end
  return out
end

local function makeIdCardsPersonal(src)
  local P = Players[src]
  if not P or P.guest or cfg().idCard == false then return end
  local plain = plainIdCards(P)
  if #plain == 0 then return end
  for i = #plain, 1, -1 do P:removeItem("id_card", 1, plain[i]) end
  if not hasCopy(P, "id_card", function(m) return m.holder == P.citizenid end) then Documents.idCard(src) end
end

lsmp.on("rlx:itemAdded", function(src, item, _, metadata)
  if not enabled() or item ~= "id_card" or (type(metadata) == "table" and next(metadata) ~= nil) then return end
  lsmp.createThread(function() makeIdCardsPersonal(src) end)
end)

-- Once per character: the papers they should have (characters made before).
lsmp.on("rlx:playerLoaded", function(src)
  if not enabled() then return end
  lsmp.createThread(function()
    makeIdCardsPersonal(src)
    local P = Players[src]
    if not P or P.guest or (P.metadata and P.metadata.papers) then return end
    if cfg().idCard ~= false and not hasCopy(P, "id_card", function(m) return m.holder == P.citizenid end) then
      Documents.idCard(src)
    end
    if cfg().licenseCards ~= false then
      for license in pairs(type(P.metadata.licenses) == "table" and P.metadata.licenses or {}) do
        if not hasCopy(P, "license_card", function(m) return m.license == license and m.holder == P.citizenid end) then
          Documents.licenseCard(src, license)
        end
      end
    end
    if cfg().vehiclePapers ~= false then
      for _, v in ipairs(Vehicles.getByOwner(P.citizenid) or {}) do
        if not hasCopy(P, "vehicle_papers", function(m) return m.plate == v.plate end) then Documents.vehiclePapers(src, v.plate) end
      end
    end
    P:setMeta("papers", true)
  end)
end)
