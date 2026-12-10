## 1. Zones
- [x] 1.1 Retune seats and reach so most systems lie in a zone; contested borders kept
- [x] 1.2 Ancient zones (8% of seats, never round Home)
- [x] 1.3 Name marks follow the flavour aspect

## 2. Site planner
- [x] 2.1 `sim/siteplan.lua`: hub, derelicts by influence, kits, anchors, city by setting body, relic, quotas by depth
- [x] 2.2 `sim/sector.lua` `plane_far` builds plane locales from the plan; legacy sectors unchanged
- [x] 2.3 Variant lattice and blueprint palettes for stations
- [x] 2.4 Relic siblings from neighbouring cells

## 3. Map
- [x] 3.1 Zones zoom, zone colours, contested stripes, dead and ancient marks, zone label and row

## 4. Verification
- [x] 4.1 `tests/lua/zones_spec.lua`, known-answer vector re-written
- [x] 4.2 Projection check of the VERSION 27 replays; replays re-recorded
- [ ] 4.3 Full local gate (ctest, Lua and C coverage at 95% or more, `openspec validate --all --strict`)
