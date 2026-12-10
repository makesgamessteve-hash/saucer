# Change: Civ cohorts, Veil rings and brighter wonders (endless plane Phase 7)

## Why
Past ring 6 the plane reused the same eight civs Home already knows, so far stations and cities looked like the
ones nearby. The Veil rings were a rule in the data with nothing to see, and the wonders read grey through the space fog.

## What Changes
- A new cohort of civs every `cohort_rings` (6) rings: each cohort is a full roster of its own (names, design
  language, palettes) under the child seed "cohort" k, older and stranger than the one before (era, biology and scale
  lean; one of three looks, elder, mythic and abyssal, sets its decay materials and lamp colour). A cohort civ's index
  is its plane civ number (cohort * 16 + m); its id ends in "_c<number>". `civs.get`, `of`, `by_id`, `roster_of`,
  `lore`, `wing` and `relation` all take cohort civs; the cohort's zones take their shape from its civs' axes.
- The first visit to a system built by a far cohort says so; the Xenoarchive lists far civs met.
- Veil rings show: a Veil system has curtains in every aspect hue round its station, says "You cross the Veil" on
  entry, wears VEIL in the map rows, and the star map draws the Veil bands round Home.
- Wonders glaze and ring over-bright in their own hue, with a hue-tinted glow at the heart.
- Ruin and city mesh sets (view/assets.lua) are freed once unused (the six most recent always kept, and any set
  drawn in the last 400 requests): every new ruin or city used to keep hundreds of meshes for the whole session, and
  a long trip (several far-cohort systems, or five or more cities) ran the engine out of its 4096 meshes.
- Wellsprings and Threads stay out (optional in the plan).

## Impact
- Code: sim/civs.lua, sim/influence.lua, sim/archive.lua, sim/game.lua, sim/galaxy.lua, sim/goingons.lua,
  view/goingons.lua, view/map.lua, view/assets.lua.
- Replays unchanged (cohorts only matter past ring 5). Specs: tests/lua/cohorts_spec.lua.
