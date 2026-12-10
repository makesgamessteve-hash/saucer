## Why

Phase 5 of the endless plane ("Havens, debt, tiers"). Bots found a retreat trap (b05b: seed 2026, `--hardcore`): with
0 credits in danger 2 on a Tier-1 Fold Core each Fold Retreat (up to 4 x 80) came out of Charge, which only
regenerates in open space, so the saucer could neither jump nor earn its way home.

## What Changes

- **Haven lattice** (`sim/plane.lua`): one Haven per 3 x 3 block of cells out to ring 6, 4 x 4 to ring 9, 5 x 5 beyond
  (the lowest-hash existing cell; Home is its block's). It replaces the old per-zone Haven chance. A Haven is at most
  two Tier-1 jumps away out to ring 6.
- **Tow to a Haven** (`sim/game.lua`, `sim/haven.lua`): alone, a Fold Retreat outside a Haven folds you on to the
  nearest one, free of Charge; a co-op party stays together at the local trader.
- **Tow debt** (`sim/hull.lua`): the bill table {40, 80, 140} and the repeat-tow streak are unchanged; the unpaid part
  becomes `p.debt` at danger 2 and up (forgiven in home space as before), never Charge. Half of every sale repays it
  (`sim/trade.lua`). Past 3 top bills (420 c) it blocks Fold Core upgrades, nothing else. Hardcore keeps losing all
  cargo and adds debt.
- **Limp reserve**: a tow never leaves you under the Charge of one Tier-1 jump (40).
- **Drift Gleaning**: every system but Home holds a sentry-free salvage field near arrival (an ownerless cache of 3
  cold items worth 60 to 120 c x (1 + 0.25 x tier) in all), so there is always a way to earn.
- **Relay beacons**: docking at a Haven's trader lights its relay (`state.relays`, saved); a jump from or to a lit
  relay costs 40% less Charge. Havens are ringed on the star map and tagged HAVEN in the list.
- **Fold Core T4 to T6** (65 / 95 / 140 ly; 26 / 24 / 22 Charge; 1400 / 2000 / 2800 c): each needs an aspect part
  from a wonder, given on the first arrival at a wonder system (lens: ring 3-4, keel: 5-6, knot: 7 and out) and used
  up by the upgrade.
- **Return reserve**: the rail's CHG bar carries a tick for the Charge to reach the last Haven you docked at (Home by
  default); the STAT page shows TOW DEBT.
- Phase 4 polish: the SIG badge shows the strength as a digit and bars at least 3 px tall; the game's narrow map panel
  shows the cone's bearing and ring under its title.

## Impact

- The plane's hash in the state moved (the Haven lattice changed which systems are Havens, and their danger). The
  add-story-pull recordings replay to their hashes with the old plane hash put back (`plane_hash=...,relays`); both
  seed-42 replays were re-recorded. Nothing else in them drifted (no jumps, no retreat outside Home, docking at Home
  lights nothing).
- Deviations: Haven spacing does not widen x1.5 in hardcore (the lattice stays a pure function of the seed);
  Gleaning finds sell at any trader, not only the nearest Haven; jump Charge stays flat per tier (no distance scaling);
  Havens post no ferry requests yet.
