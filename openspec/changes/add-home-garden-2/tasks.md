## 1. Data and the split

- [x] 1.1 `home/plants.lua`: pot, planter, hydroponic rack, grow lamp, twelve species with distinct looks
- [x] 1.2 `sim/garden.lua` holds the four-bed rules moved out of `sim/decor.lua`, with the same saved bed shape
- [x] 1.3 Meshes for the containers, the lamp and each species stage in `meshes/furniture.lua`

## 2. Rules

- [x] 2.1 A pot, planter or rack is furniture: edit mode places and moves it. What it grows is `p.home.pots`, created on the first plant, compost or pocketed seed
- [x] 2.2 Water still gates growth. The dome and the tractor window are sunlit. The lower deck is dim (half speed) unless a grow lamp is near, the room's cabin lights are on, or the plant is in a greenhouse. A hydroponic rack waters itself
- [x] 2.3 One kitchen scrap makes one compost. Compost on a plant makes the next stretch 25% faster. Growth is computed from the sim clock, not per tick
- [x] 2.4 A ripe plant stocks the pantry, pet crumbs or a dried bouquet. A perennial starts again. A guest's harvest goes to the host pantry
- [x] 2.5 Seeds are pocketed from a landing's flora, a looted relic vault and a city market, each from its own child seed, and from the trader. Pocketing twice does not give a second packet
- [x] 2.6 Two grabs of one slot on one tick use the loot tie-break

## 3. View

- [x] 3.1 Placed containers draw their plants at the slot, one mesh per species and stage
- [x] 3.2 An untouched Villa draws no pot plants

## 4. Verification

- [x] 4.1 `tests/lua/garden_spec.lua` covers the new module
- [x] 4.2 `tests/game/garden2.lua` and `tests/game/garden2_guest.lua` (and `--restore-every-tick` for the solo path)
- [x] 4.3 VERSION stays 25; seed-42 slice and co-op replays are unchanged
- [x] 4.4 `openspec validate --all --strict`; coverage at least 95% for C and for Lua
