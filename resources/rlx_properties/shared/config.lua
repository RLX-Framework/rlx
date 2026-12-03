-- RLX Properties: the homes of the server.
--
-- Owners, keys, prices and interiors are kept by the RLX core (properties
-- module, table rlx_properties): this resource is the doors, the menus and the
-- blips. The interiors a property can use, the share paid back on a sale and
-- the jobs that may search a home are in rlx/shared/config.lua
-- (Config.Properties).
--
-- Create properties in game: stand at the door, /property, "Create here".
-- Or list them below: they are created (or updated) when the server starts.

PropertiesConfig = {
  -- Blips: properties for sale (everyone), and those a player owns or holds a key of (only them).
  blips = {
    forSale = { sprite = 350, color = 2, scale = 0.6, show = true },
    owned = { sprite = 40, color = 3, scale = 0.75 },
  },
  -- The staff command (/property) and its permission.
  command = "property",
  permission = "rlx.properties.admin",
  -- Seconds the people inside have to open the door to a visitor.
  ringSeconds = 15,
  -- Seconds to force a door (Config.Properties.raidJobs of rlx).
  raidSeconds = 8,
}

-- Properties created when the server starts (the staff can add others in game).
-- interior: a key of Config.Properties.interiors (rlx): motel, low, medium, trailer, house.
PropertyList = {
  -- { id = "grove_1", label = "Grove Street, 1", interior = "low", price = 45000,
  --   entrance = { x = 0.0, y = 0.0, z = 0.0, heading = 0.0 } },
}
