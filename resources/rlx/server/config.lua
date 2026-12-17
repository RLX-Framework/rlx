-- RLX: server-only settings (never sent to players).
--
-- The framework's MySQL / MariaDB database. Tables are created at start.
-- The resource must leave the sandbox to connect: in
-- resources.json, "rlx": { "sandbox": false }.

ServerConfig = {
  database = {
    host = "127.0.0.1",
    port = 3306,
    user = "rlx",
    password = "CHANGE_ME",
    database = "rlx",
    connectionLimit = 8,
    -- Optional: connectTimeoutMs = 10000 (opening a connection), queryTimeoutMs = 60000
    -- (a query that takes longer fails, instead of waiting forever on a stuck database).
  },

  -- Log to Discord (logs module): one webhook address per category.
  -- Empty = nothing sent for this category ("default" is used for the others).
  -- A resource can log in its own category: RLX.Log("garage", ...).
  webhooks = {
    default = "",
    joins = "",   -- arrivals, departures, characters created / deleted
    money = "",   -- money movements above Config.Logs.moneyThreshold
    items = "",   -- items given between players
    admin = "",   -- administration commands
    deaths = "",  -- deaths
    reports = "", -- reports and tickets (/report, RLX.CreateReport)
  },
  -- Name shown by Discord for the log messages.
  webhookName = "RLX",
}
