## Why

Phase 3 of the endless plane ("Zones and planner"). Steve wants stations and alien cities that are interesting, sit in
varied settings (orbiting a moon or a planet, inside an asteroid belt, at a ringed giant's ring edge) and never look
alike within a species, and influence zones across the star map instead of a field that was about 40% dead space.

## What Changes

- **Zones cover the plane**: seats in 88% of provinces (was 70%), every seat reaches 1.35x further, the fringe starts
  at 0.06 (was 0.1). Within 400 ly of Home, dead space fell from 42.5 / 32.8 / 41.6% (seeds 42 / 7 / 1234) to
  8.2 / 5.8 / 13.4%; contested borders rose from 2.4 / 2.8 / 1.2% to 9.3 / 9.6 / 4.3%. A few seats (8%, never round
  Home) are **ancient**: their civ is long gone, the zone holds ruins, hulks and relics and its station is run by a
  neighbour or a free trader.
- **Names follow the look**: a system's name mark is the aspect that drives its star, setting, look and hazard.
- **The site planner** (`sim/siteplan.lua`, new, pure): per plane system the hub station (the zone owner's), 2 to 5
  derelict sites (civs drawn by influence plus a free share; a kit the civ builds), each with an **anchor** in the
  setting (orbit, belt, ring, star, deep) that sets where it sits; a body **city** whose body follows the setting
  (moon setting: moon city; belt, Trojan or debris: asteroid city; planet: planet city) with depth **quotas**
  (core 70%, march 50%, fringe 25%, dead 10%, ancient 35%); and a **relic** (most in dead and ancient zones).
  `sim/sector.lua` builds plane locales from the plan (`plane_far`); the legacy sectors keep `far` unchanged.
- **Variant lattice**: every station gets a blueprint number (3i + 7j + 11 civ) mod 61, which never repeats for one
  species within 4 cells; `sim/stationhull.lua` rearranges and tones the civ's palette by it (6 orders x 11 tones,
  all 61 differ), on top of each system's own hull geometry.
- **Relic siblings on the plane**: the same species' relics within 4 cells that rank lower by hash.
- **Zones on the map**: a third map zoom, Zones (120 ly), colours each revealed system's cell by its zone's civ
  (brighter toward the core), stripes contested borders with the rival's colour, greys dead space and shows ancient
  zones violet; the map card and a "Zone:" row name the zone ("Oquun march, contested by Qamoum (war)").
- `sim/civs.lua` `roster_of` maps a plane civ number to the roster.

## Hash

The plane changed (zones and names), so `plane.hash`, which the state carries as `plane_hash`, changed: the state
hash moved for that one field. Projection check: the Phase 2 (VERSION 27) seed-42 recordings, kept as fixtures, replay
with every checkpoint matching when only `plane_hash` is set back to its old value
(`--hash-skip plane_hash=-98651246339562237`; new ctests `replay_*_seed42_v27_projected`). The live replays are
re-recorded: slice `aa621fe6d2f720e3` (was `396b6688c845bafb`), co-op `def4f0d01699de8e` (was `7f8350c57eb5b2fa`).

## Impact

- Specs: `endless-plane` (ADDED)
- Code: `sim/siteplan.lua` (new), `sim/influence.lua`, `sim/plane.lua`, `sim/galaxy.lua`, `sim/sector.lua`,
  `sim/civs.lua`, `sim/stationhull.lua`, `view/map.lua`, `data/base/galaxy/plane.lua`
- Tests: `tests/lua/zones_spec.lua` (new), `tests/data/plane_kat.txt` (re-written, adds the ancient flag),
  `planegame_spec`, replays and fixtures
