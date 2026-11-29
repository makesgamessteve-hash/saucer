## Why

Phase P6 of the approved Villa plan. The saucer should already be bigger on the inside when you wake up: a fold door beside the bedroom wardrobe, a free stretch of corridor, and a shimmer where it runs out. Fold anchors from relics hold more of it open and fit rooms into the side bays. Credits and materials do not pay for rooms.

## What Changes

- ADDED `saucer-interior`: Bedroom fold door
- ADDED `saucer-interior`: Annex corridor
- ADDED `home-decor`: Annex rooms
- ADDED `fold-jumps`: No fold while the Annex is occupied
- ADDED `items-and-identification`: Fold anchor
- ADDED `coop-local`: Guests may use the Annex
- ADDED `save-system`: State version 26 and a lazy Annex

The bedroom door is in the base layout, so every game has it and the seed-42 replays are re-recorded. Annex progress is `p.home.annex`. A missing table, including a version 25 save, is the free stub: one 8 m segment, two sealed bays, no rooms.

## Impact

- Extends `saucer-interior`, `home-decor`, `fold-jumps`, `items-and-identification`, `coop-local`, `save-system`
- State VERSION 26. The bedroom collision and `state.version` change every game, which is why `tests/replays/slice_seed42.srep` and `coop_seed42.srep` are re-recorded. `--materials off` replays play those same files.
- A game that never enters the Annex and never spends an anchor does not create `p.home.annex`.
- Fold anchors are a fixed item type. They are not in the random loot roll, so other drops are unchanged. The first relic out of the home sector (sector `RELIC_FIRST`, and a relic pinned in the home sector) always carries one.
- Ship systems stay host-only. Entering, unfurling and fitting rooms are home-life, so a docked guest may do them. The anchors and the rooms stay on the host.
