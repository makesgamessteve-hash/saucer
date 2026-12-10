## Why

Steve asked for a truly endless universe on a plane: generated on demand, with star systems changing in concentric
rings and in nine directions (more hellish, cold, heavy, crystalline, stony, abstract ...), plus alien influence zones
that decide the stations and cities found on planets, in orbits, in asteroid belts and round stars. The concept Page
("Saucer: an endless universe on a plane") splits the work into eight phases. This change is Phase 0, the spike:
the two pure generators, known-answer vectors, a map tool and a measured stub cost, with nothing wired into the game.

## What Changes

- **The plane** (`sim/plane.lua`, new): square cells of 10 ly, at most one system per cell, jittered; slow noise carves
  voids and lifelines keep every system one T1 jump from a neighbour. Distance sets the ring (`floor(sqrt(d / 8))`),
  the bearing picks one of nine aspects (Ember, Stone, Weight, Hush, Frost, Prism, Abstract, Tide, Verdant; fixed
  compass order rotated by the seed, ragged borders, the Veil every 7th ring). A stub holds the system's position,
  ring, aspect weights, zone, star, setting, danger (capped at 3), Haven and wonder flags and a catalogue name.
  `reach_set` lists what a Fold Core reaches plus a dim halo in a fixed order; `hash` covers rings 0 to 3.
- **Influence zones** (`sim/influence.lua`, new): one civ seat per 120 ly province, shaped by the civ's social axis
  (hive patchy, caste corridor, council triple, nomad arc, gestalt huge and faint, solitary tiny), tuned by tech and
  aspect, with core, march, fringe and dead depth and contested lenses carrying a history relation. A new civ cohort
  every 6 rings; cohort 0 is the universe roster.
- **Tuning** (`data/base/galaxy/plane.lua`, new): the Page's recommended defaults (Heart in ring 5, danger cap 3,
  mild hazards on, cohorts every 6 rings).
- **Tools** (`tools/plane/`): a dump spec (map data plus the stub cost measurement) and `plane_map.py`, which draws a
  400 ly map: aspect hues, zone stipple and borders, rings, systems by danger, Havens, wonders, seats.
- Pure functions of the universe seed and cell coordinates: integer hashing and `saucer.math` only, no clock,
  no `math.random`, no `pairs()` order. Caches are bounded and change only speed.
- Nothing calls the new modules yet and nothing is added to the state: VERSION stays 26, the seed-42 slice and co-op
  replay hashes are unchanged.

## Impact

- Specs: `endless-plane` (ADDED)
- Code: `sim/plane.lua`, `sim/influence.lua`, `data/base/galaxy/plane.lua`; tests `tests/lua/plane_spec.lua`,
  `tests/data/plane_kat.txt`; tools `tools/plane/`
- Measured: about 1,700 VM instructions per stub; a T6 reveal (391 systems) about 2.1M instructions
