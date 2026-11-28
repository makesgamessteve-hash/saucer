## 1. Data and layout

- [x] 1.1 `saucer/plans.lua`: lower-deck presets (classic, wide bedroom, wide bathroom, a hidden sealing plan), dome presets (open, walled), the bedroom/bathroom swap pair, floor/wall/tint slots from the material library
- [x] 1.2 `sim/plans.lua` applies a preset onto a private copy: shift the divider, mirror the cabins, add dome walls, paint finishes and cabin lights
- [x] 1.3 `layout.of` returns the base table when there is no move and no plan, and a composed copy otherwise

## 2. Rules

- [x] 2.1 Reachability refuses a plan that strands a station, a door or the hatch, including the sealing preset
- [x] 2.2 A plan that would leave someone inside a new wall is refused
- [x] 2.3 Undo restores the previous plan; undoing the only plan removes `p.home` when nothing else is stored there
- [x] 2.4 Same-tick plan requests for one house use the loot tie-break
- [x] 2.5 The Home planner lists the offered presets, the swap, and repaint / clear for the room you are standing in
- [x] 2.6 A docked guest applies the plan to the host; helm, lab and the other ship systems stay fixed and host-only

## 3. View

- [x] 3.1 Group meshes and door leaves rebuild for a plan revision; an untouched Villa keeps the default meshes
- [x] 3.2 A floor plate, wall finish and cabin-light tint draw only when that room has a finish

## 4. Verification

- [x] 4.1 `tests/lua/plans_spec.lua` covers the new module
- [x] 4.2 `tests/game/plans.lua` and `tests/game/plans_guest.lua` (and `--restore-every-tick` for the solo path)
- [x] 4.3 VERSION stays 25; seed-42 slice and co-op replays are unchanged
- [x] 4.4 `openspec validate --all --strict`; coverage at least 95% for C and for Lua
