## 1. Species, needs and AI

- [x] 1.1 Species data in `home/pets.lua`
- [x] 1.2 `sim/pets.lua`: lazy `p.home.pets`, needs, sulk, no death / breeding / leaving
- [x] 1.3 Deterministic 10 Hz staggered AI on the walk raster
- [x] 1.4 Perks: Comfort, co-pilot chirp, pollinate, finder

## 2. Acquisition and guests

- [x] 2.1 Relic eggs (own seed), lab identify, hatch in a habitat
- [x] 2.2 City pet shops (own seed) and a rare surface critter that boards on lift-off
- [x] 2.3 Docked guests may pet, play and feed; they cannot take a pet home

## 3. Habitat and view

- [x] 3.1 Habitat Annex room, bay_span / room_box, kit mesh under budget
- [x] 3.2 `view/pets.lua`: procedural low-poly bodies, bob / hop / flutter

## 4. Verification

- [x] 4.1 `pets_spec`: needs, AI determinism, guest feeding, no death
- [x] 4.2 Solo and guest game tests, with `--restore-every-tick` on the solo path
- [x] 4.3 VERSION stays 26; seed-42 hashes unchanged
- [x] 4.4 `openspec validate --all --strict`; coverage at least 95% for C and for Lua
