## 1. Aspect data and rules
- [x] 1.1 Aspect look, aura and music rows and hazard tuning in `data/base/galaxy/plane.lua`
- [x] 1.2 `sim/aspects.lua`: aspect of a system, hazard strength and factors
- [x] 1.3 Plane stubs keep their flavour aspect; `galaxy.sector` exposes it

## 2. Play
- [x] 2.1 Settings take the plane's setting and star and tint by aspect
- [x] 2.2 Hazards: Charge and shield regeneration, open-space drain, city pull; arrival message and panel line
- [x] 2.3 Sky going-ons, nebula tint, metal sky, music mood

## 3. Map polish
- [x] 3.1 Title "SYSTEMS", one-line Here, visible reach ring, larger dots

## 4. Verification
- [x] 4.1 `tests/lua/aspects_spec.lua`; seed-42 replays unchanged
- [x] 4.2 Screenshot tour `tools/shots/aspects.lua`
- [ ] 4.3 Full local gate (ctest, Lua and C coverage at 95% or more, `openspec validate --all --strict`)
