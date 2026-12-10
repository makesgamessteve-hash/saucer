## 1. Plane ids and reach
- [x] 1.1 Integer coordinate-key ids, legacy pins next to their parents, `galaxy.sector`, `distance`, `reach`
- [x] 1.2 Fold Core `reach` (18, 30, 45 ly) replaces links and hops in `in_range`
- [ ] 1.3 New universes pin-free (deferred to Phase 4: the mystery, story, cities and relics still use sectors 1-7)

## 2. Atlas
- [x] 2.1 `sim/atlas.lua`: run-length revealed and visited rows; reveal at the start and on arrival
- [x] 2.2 "Star map: N new systems in sight" message

## 3. Map
- [x] 3.1 Panel rows: known sectors, then the 8 nearest systems in reach; zoom row
- [x] 3.2 `view/map.lua`: pannable star map round the cursor's system

## 4. Saves, net and replays
- [x] 4.1 VERSION 27, atlas saved, VERSION 26 migration with the sectors pinned
- [x] 4.2 `state.plane_hash` in the hashed state
- [x] 4.3 `--hash-skip` projection; VERSION 26 replays match projected; seed-42 replays re-recorded

## 5. Verification
- [x] 5.1 `tests/lua/planegame_spec.lua`
- [x] 5.2 Headless play check and map screenshots (`tools/shots/plane_map.lua`)
- [ ] 5.3 Full local gate (ctest, Lua and C coverage at 95% or more, `openspec validate --all --strict`)
