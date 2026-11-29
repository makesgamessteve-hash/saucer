## Why

Phase P5 of the approved Villa plan. Trips should bring something back for the house: a relic piece in that civ's design language, a souvenir from a landing, and a stall in each city. Matching pieces on show give a small Comfort bonus. They do not make the ship stronger.

## What Changes

- ADDED `home-decor`: Relic decor in a civ's design language
- ADDED `home-decor`: Planet souvenirs and city stalls
- ADDED `home-decor`: Set bonuses
- ADDED `coop-local`: A guest may place decor
- ADDED `save-system`: Lazy `p.home.curios`, no version bump
- ADDED `cities`: A souvenir stall
- ADDED `landing`: A planet souvenir

New behaviour lives in `sim/decorgen.lua`, which samples `sim/language.lua`. Loot offers are wired through `sim/relicloot.lua`, `sim/cities.lua` and `sim/landing.lua`, each on its own child seed. VERSION stays 25. Seed-42 slice and co-op replays are not re-recorded.

## Impact

- Extends `home-decor`, `coop-local`, `save-system`, `cities`, `landing`
- No state VERSION bump. A game that never pockets a relic piece or a souvenir does not create `p.home.curios`.
- Comfort's regen rule is unchanged: 2% per point, capped at 50%. A finished set adds one Comfort point in that room, once.
- Relic decor, the city stall and the landing souvenir each use a child seed, so hall loot, trader requests and the older seed offers are unchanged until the player pockets one.
- Ship systems stay host-only. Placing decor is home-life, so a docked guest may do it. The piece goes into the host's store.
