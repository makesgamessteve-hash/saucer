-- SPDX-License-Identifier: MIT
-- add-station-fauna: the creatures and plants living in stations (design.md §3). Mods may override or extend this file.
--   size:   meters (body length or wingspan); class tiny | small | medium | big | giant
--   temper: curious (comes closer) | shy (runs and hides). Never hostile.
--   quirk:  swarm | flee_vent | snatch | perch | follow | nudge | flee | block | drift | glide | coil
--           (relic forms: ride | scatter | part | swim)
--   homes:  trader-station area kinds (hangar, concourse, passage, market, bar, wing_passage, atrium, shaft, brood,
--           garden, shrine) and relic room kinds (relic_hall, relic_trunk, relic_shaft, relic_passage, relic_chamber,
--           relic_core)
--   count:  { min, max } individuals (a swarm counts as one); fly: { lo, hi } height band in m (nil: on the floor)
--   speed:  x the walking speed; notice / fear / keep: m; weight: draw weight; families: hull-family skins
return {
  fauna = {
    { id = "lint_motes", name = "Lint motes", size = 0.05, class = "tiny", temper = "curious", quirk = "swarm",
      homes = { "concourse", "market", "bar", "passage" }, count = { 1, 2 }, swarm = 40, fly = { 1.2, 2.2 },
      speed = 0.6, notice = 8, keep = 1.2, weight = 3, color = { 1.0, 0.9, 0.6 }, accent = { 0.6, 0.9, 1.0 } },
    { id = "pipe_skitter", name = "Pipe skitter", size = 0.25, class = "small", temper = "shy", quirk = "flee_vent",
      homes = { "concourse", "passage", "hangar", "wing_passage" }, count = { 3, 6 }, speed = 1.3, fear = 5,
      weight = 3, color = { 0.2, 0.45, 0.4 }, accent = { 1.0, 0.45, 0.1 } },
    { id = "glint_pip", name = "Glint pip", size = 0.35, class = "small", temper = "curious", quirk = "snatch",
      homes = { "market", "bar", "concourse" }, count = { 2, 3 }, speed = 1.2, notice = 10, keep = 0.8, weight = 2,
      color = { 0.15, 0.22, 0.55 }, accent = { 1.0, 0.8, 0.2 } },
    { id = "bulb_snail", name = "Bulb snail", size = 0.2, class = "small", temper = "shy", quirk = "perch",
      homes = { "bar", "passage", "garden", "brood" }, count = { 3, 6 }, speed = 0.15, fear = 3, weight = 2,
      color = { 0.55, 0.38, 0.28 }, accent = { 0.4, 1.0, 0.7 } },
    { id = "vent_gull", name = "Vent gull", size = 0.9, class = "medium", temper = "curious", quirk = "follow",
      homes = { "hangar", "market", "concourse" }, count = { 2, 4 }, fly = { 2.0, 5.0 }, speed = 1.1, notice = 14,
      keep = 3, weight = 3, color = { 0.92, 0.92, 0.88 }, accent = { 1.0, 0.55, 0.1 } },
    { id = "mop_hound", name = "Mop hound", size = 1.1, class = "medium", temper = "curious", quirk = "nudge",
      homes = { "concourse", "market", "hangar" }, count = { 1, 3 }, speed = 0.9, notice = 12, keep = 0.9, weight = 3,
      push = 0.5, color = { 0.8, 0.48, 0.2 }, accent = { 1.0, 0.45, 0.55 } },
    { id = "stilt_wader", name = "Stilt wader", size = 2.4, class = "medium", temper = "shy", quirk = "flee",
      homes = { "atrium", "garden", "hangar" }, count = { 2, 3 }, speed = 1.0, fear = 9, weight = 2,
      color = { 0.95, 0.5, 0.6 }, accent = { 1.0, 0.85, 0.2 } },
    { id = "ledge_sloth", name = "Ledge sloth", size = 4.0, class = "big", temper = "curious", quirk = "block",
      homes = { "passage", "bar", "wing_passage" }, count = { 1, 1 }, speed = 0.3, notice = 10, keep = 1.5, weight = 2,
      color = { 0.42, 0.3, 0.18 }, accent = { 1.0, 0.95, 0.75 } },
    { id = "bale_drifter", name = "Bale drifter", size = 5.0, class = "big", temper = "curious", quirk = "drift",
      homes = { "hangar", "atrium", "market", "relic_hall", "relic_chamber" }, count = { 1, 2 }, fly = { 3.0, 7.0 },
      speed = 0.35, notice = 16, keep = 2.5, push = 0.4, weight = 2, color = { 0.85, 0.45, 0.85 }, accent = { 0.4, 1.0, 0.95 } },
    { id = "hangar_ray", name = "Hangar ray", size = 18, class = "giant", temper = "curious", quirk = "glide",
      homes = { "hangar", "atrium" }, count = { 1, 1 }, fly = { 8, 16 }, speed = 0.6, notice = 30, keep = 6, push = 0.3,
      weight = 3, color = { 0.15, 0.28, 0.55 }, accent = { 0.3, 0.95, 1.0 } },
    { id = "spire_eel", name = "Spire eel", size = 40, class = "giant", temper = "shy", quirk = "coil",
      homes = { "shaft", "brood", "relic_shaft" }, count = { 1, 1 }, fly = { 6, 40 }, speed = 0.4, fear = 14, weight = 3,
      color = { 0.38, 0.15, 0.5 }, accent = { 1.0, 0.3, 0.85 } },
    -- relic forms (flown past in the Villa)
    { id = "dome_limpet", name = "Dome limpet", size = 0.8, class = "small", temper = "curious", quirk = "ride",
      homes = { "relic_trunk", "relic_passage", "relic_hall" }, count = { 3, 5 }, fly = { 2, 10 }, speed = 1.2,
      notice = 25, keep = 0, weight = 3, color = { 0.7, 0.52, 0.32 }, accent = { 0.4, 1.0, 0.55 } },
    { id = "lantern_moths", name = "Lantern moths", size = 0.08, class = "tiny", temper = "shy", quirk = "scatter",
      homes = { "relic_trunk", "relic_shaft", "relic_chamber" }, count = { 2, 4 }, swarm = 30, fly = { 3, 20 },
      speed = 1.0, fear = 20, weight = 3, color = { 1.0, 0.75, 0.3 }, accent = { 1.0, 0.95, 0.7 } },
    { id = "trunk_shoal", name = "Trunk shoal", size = 0.3, class = "small", temper = "shy", quirk = "part",
      homes = { "relic_trunk", "relic_passage" }, count = { 1, 3 }, swarm = 60, fly = { 3, 18 }, speed = 1.4, fear = 30,
      weight = 3, color = { 0.55, 0.8, 0.9 }, accent = { 1.0, 0.5, 0.3 } },
    { id = "hall_leviathan", name = "Hall leviathan", size = 80, class = "giant", temper = "curious", quirk = "swim",
      homes = { "relic_hall", "relic_core" }, count = { 1, 2 }, fly = { 20, 120 }, speed = 0.5, notice = 160, keep = 40,
      push = 0.5, weight = 4, color = { 0.42, 0.55, 0.68 }, accent = { 0.9, 0.95, 0.6 } },
  },
  flora = {
    { id = "moss_curtain", name = "Moss curtain", size = 4, react = "part", homes = { "passage", "bar", "relic_trunk" } },
    { id = "lamp_lily", name = "Lamp lily", size = 0.6, react = "close", homes = { "garden", "brood", "market" } },
    { id = "reach_vine", name = "Reach vine", size = 3, react = "curl", homes = { "atrium", "garden", "wing_passage" } },
    { id = "puff_cap", name = "Puff cap", size = 0.4, react = "puff", homes = { "hangar", "brood", "relic_chamber" } },
    { id = "frond_tree", name = "Frond tree", size = 30, react = "sway", homes = { "atrium", "garden", "relic_hall", "relic_core" } },
    { id = "glass_kelp", name = "Glass kelp", size = 12, react = "wake", homes = { "shaft", "relic_shaft", "relic_hall" } },
  },
  -- hull-family skins: a tint mixed into every species, and draw-weight multipliers by class
  families = {
    coral = { tint = { 1.0, 0.65, 0.6 }, favour = { small = 1.5 } },
    crystal = { tint = { 0.7, 0.9, 1.0 }, favour = { giant = 1.5 } },
    spiral = { tint = { 0.85, 0.75, 1.0 }, favour = { medium = 1.5 } },
    shells = { tint = { 0.95, 0.9, 0.75 }, favour = { big = 1.5 } },
  },
  rules = { trader = 5, wing_bonus = 6, relic = 5, flora = 3, max_creatures = 30 },
  tune = {
    nudge_cool = 6, nudge_max = 0.6, block_max = 12, block_min = 6, block_shoo = 1.5, block_again = 90,
    snatch_max = 5, snatch_drop = 20, snatch_catch = 1.3, snatch_cool = 45, bored = 25, hide_calm = 4,
  },
}
