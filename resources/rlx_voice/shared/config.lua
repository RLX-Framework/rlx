-- RLX Voice: settings. Voice goes through LS:MP (no Mumble, no
-- separate server): the server decides who hears whom.

VoiceConfig = {
  -- Voice ranges, in meters. The key switches range (the RLX action
  -- "voiceRange", F11 by default: Esc > Settings > Key Bindings).
  modes = {
    { name = "whisper", range = 3.0 },
    { name = "normal", range = 12.0 },
    { name = "shout", range = 25.0 },
  },
  defaultMode = 2,
  -- An unconscious player no longer talks.
  muteDead = true,

  -- The range shown on the ground when it changes: a glowing ribbon at the range,
  -- following the ground, and a wave running out to it. Colors { r, g, b } per range.
  display = {
    -- How long it shows (ms) and how long a wave takes to reach the range.
    duration = 4200, waveMs = 1400,
    -- Points of the line around the player (more: rounder, a bit more work).
    segments = 72,
    -- Width of the ribbon in meters (its glow is 3.5 times wider, faint).
    width = 0.12,
    colors = { whisper = { 143, 211, 255 }, normal = { 61, 139, 255 }, shout = { 255, 176, 32 } },
  },

  radio = {
    enabled = true,
    -- The "radio" item is required in the inventory.
    requireItem = "radio",
    -- Talk on the radio while holding the RLX action "radio" (Caps Lock by default).
    minFrequency = 1, maxFrequency = 999,
    -- Reserved frequencies: { [frequency] = { jobs } }.
    restricted = {
      [1] = { "police", "ambulance" }, [2] = { "police" }, [3] = { "police" }, [4] = { "ambulance" }, [5] = { "ambulance" },
      [6] = { "mechanic" },
    },
    -- Small crackle while talking (game sounds).
    clicks = true,
  },
}
