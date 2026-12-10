## 1. Havens
- [x] 1.1 Haven lattice in `sim/plane.lua` (3 x 3 to ring 6, then 4 x 4, 5 x 5); Home is its block's Haven
- [x] 1.2 Tow to the nearest Haven after a solo Fold Retreat

## 2. Debt
- [x] 2.1 Unpaid tow bills become debt (danger 2+), never Charge; half of each sale repays it
- [x] 2.2 Debt past 3 top bills blocks Fold Core upgrades
- [x] 2.3 Limp reserve: never under one Tier-1 jump of Charge after a tow

## 3. Ways back
- [x] 3.1 Drift Gleaning in every system but Home
- [x] 3.2 Relay beacons lit by docking at a Haven; 40% off jumps along them
- [x] 3.3 Return-reserve tick on the CHG bar; TOW DEBT on the STAT page; Havens on the map

## 4. Tiers
- [x] 4.1 Fold Core T4 to T6 gated by wonder parts (lens, keel, knot)

## 5. Verification
- [x] 5.1 `tests/lua/havens_spec.lua`; `tests/game/retreat_trap.lua` (seed 2026, hardcore)
- [x] 5.2 Projection of the add-story-pull replays; both seed-42 replays re-recorded
