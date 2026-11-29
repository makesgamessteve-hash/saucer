## 1. The door and the space

- [x] 1.1 Bedroom fold door, frame and nav nodes in `saucer/interior.lua`, copied with a room plan
- [x] 1.2 `sim/annex.lua`: free stub, entry and exit pose, first-visit message, unfurl, fit, undo
- [x] 1.3 `data/base/annex/rooms/`: greenhouse, workshop, trophy hall. Pool cost is 2 and is not fittable yet
- [x] 1.4 Greenhouse beds hook the existing light rule. Workshop crafts from a material. Trophy hall keeps identified finds

## 2. Anchors and folding

- [x] 2.1 Fold Anchor item, `fixed` so loot rolls are unchanged, not sellable
- [x] 2.2 Relic vaults drop 0–2. The home sector and the first relic out of it always drop one
- [x] 2.3 Folding is refused, with "Someone is in the Annex", while anyone is inside

## 3. View

- [x] 3.1 Segment mesh recipe and a shimmer membrane in the bedroom door
- [x] 3.2 Inside, the steady segments, ghost segments and the fitted room

## 4. Verification

- [x] 4.1 `tests/lua/annex_spec.lua` and `tests/lua/annex_view_spec.lua`
- [x] 4.2 `tests/game/annex.lua` and `tests/game/annex_guest.lua`, plus `--restore-every-tick` for the solo path
- [x] 4.3 VERSION 26; seed-42 slice and co-op replays re-recorded. A version 25 save with no annex table loads as the stub
- [x] 4.4 `openspec validate --all --strict`; coverage at least 95% for C and for Lua
