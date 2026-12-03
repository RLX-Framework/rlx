-- RLX Vehicle Keys: keys and locking of owned vehicles.

KeysConfig = {
  -- Lock / unlock: the RLX action "lock" (L by default, Esc > Settings > Key Bindings).
  -- Range of the L key.
  distance = 10.0,
  -- Range of a key used from the inventory (the remote of its own vehicle).
  remoteDistance = 25.0,
  -- A vehicle leaving the garage is locked.
  lockOnSpawn = false,
  -- Lockpicking ("lockpick" item): duration, success chance, item broken on failure.
  lockpick = { item = "lockpick", seconds = 8, chance = 0.45, breakOnFail = true },
}

