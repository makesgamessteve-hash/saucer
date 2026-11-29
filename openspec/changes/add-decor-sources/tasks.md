## 1. Pieces

- [x] 1.1 `sim/decorgen.lua` builds relic and stall pieces from `sim/language.lua`, and planet souvenirs, all from a seed
- [x] 1.2 The same seed rebuilds the same piece. Two civs do not look the same. Many seeds of one civ differ
- [x] 1.3 A placed piece stores its id. The mesh is rebuilt from that id

## 2. Rules

- [x] 2.1 Offers in `sim/relicloot.lua`, `sim/cities.lua` and `sim/landing.lua` each use their own child seed
- [x] 2.2 Pocketing creates `p.home.curios` and puts the piece in the furniture store. Placing uses edit mode
- [x] 2.3 Three matching pieces in one room add one Comfort point. The regen rate stays 2% per point, capped at 50%
- [x] 2.4 A docked guest pockets and places into the host store. Helm, fold, tractor, lab, trade, hatch and sleep-and-save stay host-only
- [x] 2.5 Same-tick pockets of one offer use the loot tie-break

## 3. View

- [x] 3.1 Relic pieces draw from the civ's materials, edge and primitive
- [x] 3.2 A city market street draws a souvenir stall when the camera is close

## 4. Verification

- [x] 4.1 `tests/lua/decorgen_spec.lua` covers the new module
- [x] 4.2 `tests/game/decorgen.lua` and `tests/game/decorgen_guest.lua` (and `--restore-every-tick` for the solo path)
- [x] 4.3 VERSION stays 25; seed-42 slice and co-op replays are unchanged
- [x] 4.4 `openspec validate --all --strict`; coverage at least 95% for C and for Lua
