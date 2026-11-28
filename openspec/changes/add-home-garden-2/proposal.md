## Why

Phase P3 of the approved Villa plan. Containers become furniture, and light
joins water as a plant need. The four garden beds stay. Harvests go to the
pantry and can be cooked. A docked guest may plant, water and harvest into
the host's pantry.

## What Changes

- ADDED `home-decor`: Grow-slot furniture
- ADDED `home-decor`: Light joins water
- ADDED `home-decor`: Compost
- ADDED `home-decor`: Twelve species and where seeds come from
- ADDED `coop-local`: A guest may tend the host's garden
- ADDED `save-system`: Lazy `p.home.pots`, no version bump

New data: `home/plants.lua` (containers, the grow lamp, twelve species).
New script: `sim/garden.lua`, split out of `sim/decor.lua`. The four beds keep
their saved shape and their watered-time growth. Pot state is a lazy
`p.home.pots`. VERSION stays 25. Seed-42 slice and co-op replays are not
re-recorded.

## Impact

- Extends `home-decor`, `coop-local`, `save-system`
- No state VERSION bump. A game that never plants, composts or pockets a seed
  does not create `p.home.pots`, so its state matches a game that has never
  heard of the new garden.
- Growth is a function of the sim clock. The step does not walk the pots.
- Seed offers from a landing, a relic vault and a city market use their own
  child seeds, so the existing loot rolls are unchanged until the player
  pockets one.
- Ship systems stay host-only. Tending the garden is home-life, so a docked
  guest may do it. The plants and the harvest stay on the host.
