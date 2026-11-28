## Why

Phase P2 of the approved Villa plan. Walls change only through room-plan
presets. Furniture still moves freely. Helm, engine, stairs, hatch, stove and
lab stay fixed. Each room can take a floor, a wall finish and a cabin-light
tint. A docked guest may apply the same plans as the host.

## What Changes

- ADDED `home-decor`: Room-plan presets
- ADDED `home-decor`: Room swap
- ADDED `home-decor`: Per-room finishes and light tint
- ADDED `saucer-interior`: Plans are part of the resolved layout
- ADDED `save-system`: Lazy `p.home.plan`, no version bump
- ADDED `coop-local`: A guest may apply a plan

New data: `saucer/plans.lua` (presets, the bedroom/bathroom swap pair, material
slots). New script: `sim/plans.lua`. `layout.of` composes a plan onto a copy
and still returns the base table when nothing has changed. VERSION stays 25.
Seed-42 slice and co-op replays are not re-recorded.

## Impact

- Extends `home-decor`, `saucer-interior`, `save-system`, `coop-local`
- No state VERSION bump. A game that never accepts a plan does not create
  `p.home.plan`, so its state matches a game that has never heard of plans.
- A plan that would leave a station, a door or the hatch unreachable is
  refused and does not write.
- Ship systems stay host-only. The plan itself is home-life, so a docked
  guest may apply it. The result is stored on the host.
