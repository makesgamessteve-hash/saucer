## 1. Settings
- [x] 1.1 `sim/settings.lua`: the fourteen settings, star kinds, the seeded per-universe order, layout round the station anchor, rock fields clear of the dock, arrival, hull and sites
- [x] 1.2 `view/lights.lua`: far sectors take their setting's star (size, pair); the home star is unchanged
- [x] 1.3 `view/settings.lua`: sky globes, rings, bands, disk, coma, lane, fog and rock fields; `view/render.lua` hooks
- [x] 1.4 `tools/shots/settings.lua`: one shot per setting and second angles

## 2. Leaving the docked Villa
- [x] 2.1 `view/render.lua`: lower-deck rooms, engine and tractor console not drawn for an eye outside the hull
- [x] 2.2 `meshes/saucer.lua`: no seam across the hull doorway
- [x] 2.3 `sim/stationhull.lua`: crane hooks clear of the pad and the way to the back door

## 3. Verification
- [x] 3.1 `tests/lua/settings_spec.lua`
- [x] 3.2 Seed-42 slice and co-op replay hashes unchanged (with and without materials), `--restore-every-tick` matching
