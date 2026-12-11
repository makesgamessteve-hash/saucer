## Why

Steve (2026-12-11): "flora and fauna in the space stations as well as on the planets ... concentrate on things that live in
the space stations first. In each space station there should be 4 to 5 species at least that have different behaviors that
are generally not hostile but are either curious (closer to the player) or are shy and run away. They should be more an
annoyance than a real problem. Some should be small and some really really big."

Stations are the places that matter most for exploring (2026-11-24: "strange visible things, some moving but not
dangerous, the feeling that things are going on the player doesn't understand"). Today their only life is folk, strollers,
the pickpocket and render-only phenomena. This change gives every station an ecology of its own.

## What Changes

- A species catalog `data/base/station/fauna.lua` (14 fauna, 6 flora), moddable like `station/folk.lua`.
- `sim/fauna.lua`: every station (trader / alien-wing stations walked on foot, and relic stations flown in the Villa)
  draws a roster of **at least 5 species** from its seed, its hull family or builder civ, with at least one curious, one
  shy, one small and one giant species. Spawn spots by area / room kind. Pure function of the seed.
- Deterministic 10 Hz staggered AI: wander, curious approach / follow / circle / perch, shy flee / hide, and the
  annoyances: nudge (a gentle shove), block (sits in a doorway for a few seconds), snatch (lifts a few credits and drops
  them again), swarm (a cloud that orbits your head). **Never hostile**: no damage, no death, no permanent loss.
- Flora is render-only (sways, curls toward you, closes up, puffs spores, giant fronds in gardens and the heart hall).
- `view/fauna.lua`: procedural low-poly bodies sized for 480x270, giants that fill hangars, shafts and relic halls.
- Shared herd per station in `state.fauna` (lazy) so co-op players see and push the same creatures.

## Impact

- New capability `station-fauna`; touches `station-visits` (visit.step), relic play (sim/relic.lua play_step), the views.
- VERSION stays 27. `state.fauna` is lazy (nil until a player walks a station or flies inside a relic), so the seed-42
  slice and co-op replay hashes stay unchanged; old saves load with no herds and herds rebuild from the seed.
- Planet flora and fauna are outlined in `design.md` §13 and are **not** built by this change.
- The detailed plan, defaults and phases: `design.md`.
