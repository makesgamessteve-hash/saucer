-- SPDX-License-Identifier: MIT
-- Grow-slot furniture and species (OpenSpec add-home-garden-2). Containers
-- are ordinary furniture: edit mode places and moves them. A pot holds one
-- plant, a planter two, a hydroponic rack four and waters itself. Light is a
-- second need beside water: the dome and the tractor window are sunlit, the
-- lower deck is dim unless a grow lamp is nearby, the room's cabin lights are
-- on, or the plant is in a greenhouse. Dim light grows at half speed. Compost
-- from a kitchen scrap makes a plant grow 25% faster. Growth is a function of
-- the sim clock, not of ticks.
return {
  water_minutes = 40,
  dim = 0.5,
  compost_bonus = 0.25,
  lamp_range = 3.5,
  stages = { "seed", "sprout", "bloom", "ripe" },
  containers = {
    { id = "pot", name = "Clay pot", slots = 1, price = 12, comfort = 1,
      size = { 0.5, 0.5 }, h = 0.42, look = "pot", color = { 0.72, 0.38, 0.24 } },
    { id = "planter_box", name = "Planter", slots = 2, price = 28, comfort = 2,
      size = { 1.2, 0.46 }, h = 0.48, look = "planterbox", color = { 0.45, 0.32, 0.2 } },
    { id = "hydro_rack", name = "Hydroponic rack", slots = 4, self_water = true, price = 80, comfort = 3,
      size = { 1.5, 0.55 }, h = 1.55, look = "rack", color = { 0.55, 0.62, 0.66 } },
  },
  lamp = { id = "grow_lamp", name = "Grow lamp", lamp = true, price = 42, comfort = 1,
    size = { 0.42, 0.42 }, h = 1.55, look = "growlamp", color = { 0.45, 0.85, 0.55 } },
  bouquet = { id = "bouquet", name = "Dried bouquet", price = 0, comfort = 1,
    size = { 0.28, 0.28 }, h = 0.45, look = "bouquet", color = { 0.85, 0.45, 0.55 } },
  -- twelve species. The first three match the old bed seeds so a pot can grow
  -- what the beds already grow. Some are perennial, some are cut once.
  species = {
    { id = "glowmoss", name = "Glowmoss", price = 8, minutes = 30, comfort = 1,
      harvest = "glowcap", yield = "pantry", perennial = true, look = "moss",
      color = { 0.45, 1.00, 0.55 } },
    { id = "sunvine", name = "Oquun sunvine", price = 14, minutes = 45, comfort = 2,
      harvest = "sunfruit", yield = "pantry", perennial = true, look = "vine",
      color = { 1.00, 0.78, 0.20 } },
    { id = "emberleaf", name = "Velari emberleaf", price = 18, minutes = 60, comfort = 2,
      harvest = "velari_spice", yield = "pantry", perennial = true, look = "leaf",
      color = { 1.00, 0.38, 0.18 } },
    { id = "lantern", name = "Lantern gourd", price = 16, minutes = 50, comfort = 2,
      harvest = "moonpear", yield = "pantry", perennial = true, look = "gourd",
      color = { 1.00, 0.62, 0.15 } },
    { id = "pearlpod", name = "Pearl pod", price = 20, minutes = 40, comfort = 2,
      harvest = "moonpear", yield = "pantry", perennial = true, look = "pod",
      color = { 0.92, 0.90, 0.82 } },
    { id = "coppercap", name = "Coppercap", price = 12, minutes = 35, comfort = 1,
      harvest = "pet_crumbs", yield = "pet", perennial = true, look = "cap",
      color = { 0.85, 0.48, 0.22 } },
    { id = "dustfern", name = "Dust fern", price = 10, minutes = 25, comfort = 1,
      harvest = "tea", yield = "pantry", perennial = true, look = "fern",
      color = { 0.45, 0.62, 0.28 } },
    { id = "ribbonkelp", name = "Ribbon kelp", price = 15, minutes = 55, comfort = 2,
      harvest = "glowcap", yield = "pantry", perennial = true, look = "kelp",
      color = { 0.20, 0.75, 0.70 } },
    { id = "nightvine", name = "Nightvine", price = 22, minutes = 70, comfort = 3,
      harvest = "bouquet", yield = "bouquet", perennial = false, look = "vineglow",
      color = { 0.45, 0.30, 0.85 } },
    { id = "singbulb", name = "Singing bulb", price = 24, minutes = 80, comfort = 3,
      harvest = "bouquet", yield = "bouquet", perennial = false, look = "bulb",
      color = { 1.00, 0.45, 0.70 } },
    { id = "glassbloom", name = "Glass bloom", price = 26, minutes = 65, comfort = 3,
      harvest = "bouquet", yield = "bouquet", perennial = false, look = "crystal",
      color = { 0.65, 0.85, 1.00 } },
    { id = "choir", name = "Choir puff", price = 14, minutes = 45, comfort = 2,
      harvest = "pet_crumbs", yield = "pet", perennial = true, look = "puff",
      color = { 0.72, 0.55, 0.95 } },
  },
}
