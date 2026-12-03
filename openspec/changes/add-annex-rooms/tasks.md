## 1. Rooms

- [x] 1.1 Pool, aquarium, observatory, larder and sauna in `data/base/annex/rooms/`
- [x] 1.2 The pool is fittable at two anchors; the others cost one
- [x] 1.3 Observatory scan marks one lead per sector on the actor
- [x] 1.4 Larder adds pantry capacity and a house ferment crock
- [x] 1.5 Guests may use and fit the new rooms; anchors stay on the host

## 2. Swimming and buffs

- [x] 2.1 Swim mode in `sim/avatar.lua`: buoyancy, slower move, dive on look-down, no drowning
- [x] 2.2 A modest Refreshed buff after a short swim, weaker than a meal
- [x] 2.3 Blue fog when the eyes are under the water

## 3. View and renderer

- [x] 3.1 Water material kind (fresnel, ripple, caustics) packed in `sx_material`
- [x] 3.2 Low-res FBO uses `DEPTH24_STENCIL8`; SDL requests a stencil buffer
- [x] 3.3 Portal pass: stencil the door, draw the Annex with an oblique near plane, restore
- [x] 3.4 Bedroom doorway uses the portal when the door is in view; XR and lite keep the membrane

## 4. Verification

- [x] 4.1 Unit specs for the new rooms, swimming, the buff, the portal and water packing
- [x] 4.2 Solo and guest game tests (fit pool, swim/dive, Refreshed, fit another room), with `--restore-every-tick` on the solo path
- [x] 4.3 VERSION stays 26; seed-42 slice and co-op replay hashes unchanged
- [x] 4.4 `openspec validate --all --strict`; coverage at least 95% for C and for Lua
