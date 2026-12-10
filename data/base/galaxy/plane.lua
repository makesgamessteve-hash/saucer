-- SPDX-License-Identifier: MIT
-- The endless plane (OpenSpec add-endless-plane, Phase 0). Tuning for sim/plane.lua and sim/influence.lua.
-- Mods may override this file. Nothing here is saved: stubs and zones are pure functions of the seed and a cell.
-- Phase 0 only defines the plane; the game does not use it yet (the 7 sectors of sim/galaxy.lua still run).
return {
  cell = 10,                 -- light years per cell; one system per cell at most
  jitter = 3,                -- a system sits within +-3 ly of its cell centre
  exist = 0.80,              -- chance a cell holds a system outside voids
  void = { scale = 7, lo = 0.62, hi = 0.85, cut = 0.55, from = 30, full = 80 }, -- voids fade in from 30 to 80 ly
  -- Fold Core reach in ly per tier (T1..T6). Orthogonal neighbours are at most 17.1 ly apart, so T1 always works.
  reach = { 18, 30, 45, 65, 95, 140 },
  halo = 10,                 -- the dim sight halo beyond reach, ly
  ring_k = 8,                -- ring(d) = floor(sqrt(d / ring_k)): R1 8-32, R2 32-72, R3 72-128, R4 128-200, R5 200-288 ...
  veil_every = 7,            -- rings 7, 14, 21 ... blur all nine aspects
  heart_ring = 5,            -- open question 1 (default): the Heart lies in ring 5
  danger_max = 3,            -- open question 4 (default): danger stays capped at 3
  hazards = true,            -- open question 5 (default): mild aspect hazards on
  cache = 2048,              -- stubs memoised at most (evicting changes speed, never results)
  -- the nine aspects in their fixed compass order (open question 2: fixed order, the seed only rotates it).
  -- stars / settings: integer weights over
  -- sim/settings.lua STARS and LIST ids. hazard: the mild hazard Phase 2 adds (danger +1 where pure and tier >= 2).
  aspects = {
    { id = "ember", name = "Ember", mark = "E", hazard = "heat",
      stars = { redgiant = 4, red = 3, young = 3, orange = 1 },
      settings = { hot_jupiter = 4, terminator = 3, debris = 3, binary = 2, belt = 1 } },
    { id = "stone", name = "Stone", mark = "S", hazard = "rockfall",
      stars = { orange = 4, yellow = 3, red = 3 },
      settings = { belt = 4, trojan = 4, moon = 3, lagrange = 2, debris = 1 } },
    { id = "weight", name = "Weight", mark = "W", hazard = "gravity",
      stars = { dwarf = 4, blue = 3, binary = 2, white = 1 },
      settings = { binary = 4, ring_gap = 3, terminator = 3, planet = 1 } },
    { id = "hush", name = "Hush", mark = "H", hazard = "blind",
      stars = { none = 4, dwarf = 3, red = 3 },
      settings = { rogue = 4, nebula = 4, comet = 3, moon = 1 } },
    { id = "frost", name = "Frost", mark = "F", hazard = "cold",
      stars = { white = 4, blue = 3, dwarf = 3 },
      settings = { ring_edge = 4, ring_gap = 3, rogue = 2, comet = 3 } },
    { id = "prism", name = "Prism", mark = "P", hazard = "glare",
      stars = { white = 4, blue = 3, young = 3 },
      settings = { nebula = 4, lagrange = 3, ring_gap = 3, ring_edge = 1 } },
    { id = "abstract", name = "Abstract", mark = "A", hazard = "eddy",
      stars = { binary = 4, white = 2, blue = 2, young = 1 },
      settings = { lagrange = 4, binary = 4, ring_gap = 2, nebula = 1 } },
    { id = "tide", name = "Tide", mark = "T", hazard = "storm",
      stars = { yellow = 4, orange = 3, white = 3 },
      settings = { planet = 4, ring_edge = 3, trojan = 3, hot_jupiter = 2 } },
    { id = "verdant", name = "Verdant", mark = "V", hazard = "spores",
      stars = { yellow = 4, young = 3, orange = 3 },
      settings = { moon = 4, planet = 4, lagrange = 2, comet = 2 } },
  },
  -- the commons near Home (no aspect yet): today's mix
  commons = { stars = { yellow = 3, orange = 3, white = 2, red = 2 },
              settings = { moon = 2, planet = 2, belt = 2, ring_edge = 2, trojan = 2, lagrange = 2, binary = 1, comet = 1 } },
  -- influence zones
  zones = {
    province = 12,           -- cells per province side (120 ly); at most one seat each
    seat_p = 0.70,           -- the share of provinces that hold a seat (the four round Home always do)
    home_min = 0.15,         -- seats of the four Home provinces sit 0.15 to 0.55 of a province out (25 to 93 ly from Home)
    cutoff = 120,            -- a seat reaches no further than this (the 3x3 provinces round a point see it all)
    cohort_rings = 6,        -- open question 7 (default): a new cohort of civs every 6 rings
    core = 0.6, march = 0.3, fringe = 0.1,
    contest = 0.6, contest_min = 0.25,
    -- by social axis (civs/traits.lua): reach in ly and strength factor
    social = {
      hive = { reach = 66, s = 1.0 }, caste = { reach = 70, s = 1.0 }, council = { reach = 58, s = 1.0 },
      nomad = { reach = 72, s = 1.0 }, gestalt = { reach = 130, s = 0.45 }, solitary = { reach = 32, s = 1.6 },
    },
    -- tech focus -> the aspect it thrives in
    domain_aspect = { gravitics = "weight", optics = "prism", bio = "verdant", fold = "abstract", lithics = "stone",
                      resonance = "hush" },
  },
}
