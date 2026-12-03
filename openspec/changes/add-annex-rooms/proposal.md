## Why

Phase P7 of the approved Villa plan. The Fold Annex already has a free stub and three rooms. This change fits the pool (with real swimming), the aquarium, the observatory, the larder and the sauna, and shows the corridor through the bedroom door as a stencil portal.

## What Changes

- MODIFIED `home-decor`: Annex rooms — the pool is now fittable at two anchors; aquarium, observatory, larder and sauna cost one each
- ADDED `saucer-interior`: Swimming in the pool
- ADDED `saucer-interior`: Bedroom portal
- ADDED `home-life`: Refreshed buff
- ADDED `coop-local`: Guests may use the new Annex rooms
- ADDED `retro-renderer`: Stencil portal and water material
- ADDED `save-system`: Annex rooms stay on version 26

New state stays in the lazy `p.home.annex` table (and a per-player `p.obs_scan` / `p.buffs` when someone scans or swims). VERSION stays 26. Seed-42 slice and co-op replay hashes are unchanged. A game that never fits a new room and never swims or scans does not write extra tables.

## Impact

- Extends `home-decor`, `saucer-interior`, `home-life`, `coop-local`, `retro-renderer`, `save-system`
- The low-res target gains a packed depth+stencil attachment. XR and the lite materials profile keep the bedroom membrane.
- Ship systems stay host-only. Using and fitting the new rooms are home-life, so a docked guest may do them. Anchors and fitted rooms stay on the host. Observatory leads and the Refreshed buff go to the actor.
