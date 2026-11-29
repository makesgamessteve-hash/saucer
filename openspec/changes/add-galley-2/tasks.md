## 1. Data

- [x] 1.1 `home/kitchen.lua`: tags, twenty ingredients, nineteen learned recipes, three ferments, oven, grill and crock
- [x] 1.2 The six stove recipes and their buff minutes are unchanged. No buff multiplier is raised
- [x] 1.3 Meshes for the oven, the grill and the crock in `meshes/furniture.lua`

## 2. Rules

- [x] 2.1 `sim/cooking.lua`: learned recipes, tag needs, home-grown duration, plating, shared courses, crock timers
- [x] 2.2 Galley state is `p.home.pantry2`, created on first learn, fresh harvest, crock, plate or cookbook claim
- [x] 2.3 A docked guest cooks and plates into the host pantry. The recipe they learn is their own. Helm, fold, tractor, lab, trade, hatch and sleep-and-save stay host-only
- [x] 2.4 Same-tick cooks of one station use the loot tie-break
- [x] 2.5 A dish request is a pure child seed. Delivering a plated dish pays the host and does not replace a posted request
- [x] 2.6 A cookbook on the shelf, a station bar, a city market and a looted relic can teach a recipe

## 3. View

- [x] 3.1 A working crock and a galley meal draw on the placed station
- [x] 3.2 An untouched Villa draws no galley accent

## 4. Verification

- [x] 4.1 `tests/lua/cooking_spec.lua` covers the new module
- [x] 4.2 `tests/game/galley2.lua` and `tests/game/galley2_guest.lua` (and `--restore-every-tick` for the solo path)
- [x] 4.3 VERSION stays 25; seed-42 slice and co-op replays are unchanged
- [x] 4.4 `openspec validate --all --strict`; coverage at least 95% for C and for Lua
