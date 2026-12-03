## Why

Phase P8 of the Villa plan. Pets come last because they need the walk raster, pet food and a habitat, but they can still live in the Villa without the Annex. They stay home, with a helm co-pilot perch. They never die, never breed and never leave.

## What Changes

- Species data in `home/pets.lua` (~8 creatures): glow-moth, puffball, shell-crab, float-jelly, dust-fox, moss-hopper, ember-newt, glass-wisp.
- Acquisition: dormant eggs in relic vaults (own loot seed, identified at the lab, hatched in a habitat), city pet shops (own shop seed), and a rare planet-surface critter that follows the tractor home.
- Needs: food once per sim day, attention (pet or play), and a bed or habitat. A neglected pet sulks (hides, no perks) until cared for again.
- Deterministic AI on the walk raster at 10 Hz, staggered: idle, wander, follow, perch, sleep, hide. Budget at most 0.1 ms/tick for 8 pets.
- Habitat Annex room (1 anchor): biome dressing, nests, bowls, a climbing frame. Rooms stay clamped to their bay so they cannot overlap a neighbour.
- Perks: Comfort, a co-pilot perch at the helm that chirps when a sentry is near, pollinate +10 % in the garden, and finding dropped items in the Villa.
- Docked guests may pet, play and feed (care counts). A guest cannot take a pet home. State stays on the host record (`p.home.pets`, lazy).
- View-only procedural low-poly bodies with bob, hop or flutter from the tick.

## Impact

- Extends `home-life`, `home-decor`, `saucer-interior`, `coop-local`, `save-system`
- VERSION stays 26. Seed-42 slice and co-op replay hashes are unchanged: pets are lazy and new loot/shop/critter rolls use their own child seeds.
- Ship systems stay host-only. Caring for pets is home-life, so a docked guest may do it.
