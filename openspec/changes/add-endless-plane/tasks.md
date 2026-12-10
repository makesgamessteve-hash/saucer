## 1. The plane
- [x] 1.1 `sim/plane.lua`: cells, existence with voids and lifelines, rings, tiers, Veil, nine aspects, stubs, reach set, hash
- [x] 1.2 `data/base/galaxy/plane.lua`: tuning with the Page's recommended defaults

## 2. Influence zones
- [x] 2.1 `sim/influence.lua`: provinces and seats, social-axis shapes, tech fit, depth, contests and relations, civ cohorts

## 3. Tools and measurement
- [x] 3.1 `tools/plane/plane_dump_spec.lua` and `tools/plane/plane_map.py`: dump and draw a 400 ly map
- [x] 3.2 Stub cost measured (about 1,700 instructions per stub, T6 reveal about 2.1M)

## 4. Verification
- [x] 4.1 `tests/lua/plane_spec.lua` and the known-answer vector `tests/data/plane_kat.txt` (128 stubs and two hashes)
- [x] 4.2 Seed-42 slice and co-op replay hashes unchanged (nothing in the game requires the new modules)
- [ ] 4.3 Full local gate (ctest, Lua and C coverage at 95% or more, `openspec validate --all --strict`)
