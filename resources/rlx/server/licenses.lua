-- RLX: permits and licenses (licenses module). Kept in the metadata:
-- metadata.licenses = { driver = <date en ms>, ... }.

local function enabled() return Modules.on("licenses") end

function Player:getLicenses()
  local out = {}
  local l = type(self.metadata.licenses) == "table" and self.metadata.licenses or {}
  for name, since in pairs(l) do
    if type(name) == "string" then
      out[#out + 1] = { name = name, label = Registry.licenses[name] or name, since = since }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

function Player:hasLicense(name)
  local l = self.metadata.licenses
  return type(l) == "table" and type(name) == "string" and l[name] ~= nil
end

function Player:addLicense(name)
  if not enabled() then return false, "licenses module disabled" end
  if not Registry.licenses[name] then return false, "unknown license: " .. tostring(name) end
  if self:hasLicense(name) then return true end
  local data, why = Hooks.run("addLicense", { source = self.source, license = name }, { "license" })
  if not data then return false, why or E("refused") end
  local l = Util.deepCopy(type(self.metadata.licenses) == "table" and self.metadata.licenses or {})
  l[name] = lsmp.nowMs()
  local ok, err = self:setMeta("licenses", l)
  if not ok then return false, err end
  self:markDirty(true)
  lsmp.emit("rlx:licenseAdded", self.source, name)
  return true
end

function Player:removeLicense(name)
  if not self:hasLicense(name) then return false, "no license: " .. tostring(name) end
  local data, why = Hooks.run("removeLicense", { source = self.source, license = name }, { "license" })
  if not data then return false, why or E("refused") end
  local l = Util.deepCopy(self.metadata.licenses)
  l[name] = nil
  self:setMeta("licenses", l)
  self:markDirty(true)
  lsmp.emit("rlx:licenseRemoved", self.source, name)
  return true
end
