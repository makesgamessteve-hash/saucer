-- SPDX-License-Identifier: MIT
-- add-pets: species data. About eight creatures, each with a gait, a look
-- and a gentle perk. Acquisition is data: egg (relic, identified at the lab
-- and hatched in a habitat), shop (city market) or a rare surface critter.
return {
  day_minutes = 1440, -- food and attention once per sim day
  reach = 2.6,        -- Use distance for pet / play / feed
  speed = 1.05,       -- walk metres per second on the walk raster
  period = 6,         -- 10 Hz at 60 ticks/s, staggered by pet id
  comfort_sulk = 0,
  chirp_cooldown = 180, -- ticks between co-pilot chirps
  species = {
    {
      id = "glow_moth", name = "Glow-moth", source = "egg", gait = "flutter",
      size = 0.40, y_off = 0.48,
      colors = { body = { 0.45, 0.22, 0.70 }, accent = { 0.95, 0.75, 0.25 }, eye = { 1.0, 0.95, 0.6 } },
      perks = { comfort = 1, pollinate = 0.10 },
    },
    {
      id = "puffball", name = "Puffball", source = "shop", gait = "bob",
      size = 0.48, y_off = 0.24, price = 40,
      colors = { body = { 0.92, 0.78, 0.62 }, accent = { 0.85, 0.45, 0.35 }, eye = { 0.15, 0.12, 0.10 } },
      perks = { comfort = 3 },
    },
    {
      id = "shell_crab", name = "Shell-crab", source = "egg", gait = "hop",
      size = 0.46, y_off = 0.14,
      colors = { body = { 0.72, 0.38, 0.22 }, accent = { 0.35, 0.55, 0.48 }, eye = { 0.9, 0.85, 0.3 } },
      perks = { finder = true, comfort = 1 },
    },
    {
      id = "float_jelly", name = "Float-jelly", source = "egg", gait = "bob",
      size = 0.50, y_off = 0.62,
      colors = { body = { 0.45, 0.85, 0.90 }, accent = { 0.85, 0.45, 0.80 }, eye = { 1.0, 0.9, 1.0 } },
      perks = { comfort = 2, copilot = true },
    },
    {
      id = "dust_fox", name = "Dust-fox", source = "critter", gait = "hop",
      size = 0.52, y_off = 0.20,
      colors = { body = { 0.72, 0.55, 0.32 }, accent = { 0.35, 0.28, 0.22 }, eye = { 0.2, 0.55, 0.85 } },
      perks = { finder = true, copilot = true, comfort = 1 },
    },
    {
      id = "moss_hopper", name = "Moss-hopper", source = "critter", gait = "hop",
      size = 0.46, y_off = 0.18,
      colors = { body = { 0.28, 0.58, 0.30 }, accent = { 0.55, 0.35, 0.15 }, eye = { 0.95, 0.9, 0.4 } },
      perks = { pollinate = 0.10, comfort = 1 },
    },
    {
      id = "ember_newt", name = "Ember-newt", source = "shop", gait = "bob",
      size = 0.55, y_off = 0.20, price = 35,
      colors = { body = { 0.55, 0.18, 0.12 }, accent = { 1.0, 0.45, 0.12 }, eye = { 1.0, 0.85, 0.35 } },
      perks = { comfort = 2 },
    },
    {
      id = "glass_wisp", name = "Glass-wisp", source = "egg", gait = "flutter",
      size = 0.40, y_off = 0.55,
      colors = { body = { 0.70, 0.88, 0.95 }, accent = { 0.55, 0.95, 1.0 }, eye = { 0.9, 1.0, 1.0 } },
      perks = { copilot = true, comfort = 1 },
    },
  },
}
