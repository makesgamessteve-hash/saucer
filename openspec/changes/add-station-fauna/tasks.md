## 0. Plan

- [x] 0.1 `proposal.md`, `design.md` (roster, behaviours, spawning, determinism, budgets, co-op, saves, tests, phases)

## 1. Catalog, rosters and spawning (phase F1)

- [x] 1.1 `data/base/station/fauna.lua`: 14 fauna and 6 flora, sizes, temperaments, quirks, homes, family skins
- [x] 1.2 `sim/fauna.lua` roster(seed, family|civ): >= 5 species, >= 1 curious, >= 1 shy, >= 1 small, >= 1 giant
- [x] 1.3 Spawn for trader / alien-wing layouts by area kind; flora spots; counts and caps; pure, own child seed
- [x] 1.4 `fauna_spec`: rosters over 64 seeds, every family, determinism, spots free and inside their area

## 2. On-foot AI in trader and alien stations (phase F2)

- [x] 2.1 Lazy shared herd `state.fauna[key]`, created on the first player on foot, dropped when the last leaves
- [x] 2.2 10 Hz staggered AI on the station nav graph: wander, curious (approach, follow, circle, perch), shy (flee, hide)
- [x] 2.3 Annoyances: nudge (<= 0.6 m, never into a wall), block (<= 12 s, push 1.5 s or Use shoos), snatch (credits
      always come back), swarm; Use pets a curious creature
- [x] 2.4 Wired into `visit.step` after the walk; co-op: nearest player drives each creature
- [x] 2.5 Specs: AI determinism, no hostility, nudge bounds, block timeout, snatch refund on leaving, save round trip,
      restore-every-tick, co-op shared herd; `tests/game/fauna.lua` (ctest `game_fauna`, `game_fauna_restore_every_tick`)

## 3. Station view (phase F3)

- [x] 3.1 `view/fauna.lua`: procedural bodies per body plan, family tints, gait from the tick, giants
- [x] 3.2 Render-only flora with eye reactions; swarms as sprites; distance culling and draw caps
- [x] 3.3 Drawn from `view/station.lua`; view spec with the fake view; screenshots in `/workspace/saucer/fauna_shots/`

## 4. Relic stations (phase F4)

- [x] 4.1 Relic rosters from the builder civ; spawns per room kind (halls, trunks, shafts, chambers, the heart)
- [x] 4.2 (render-only first cut, reacting to the eye) Flying AI around the Villa: leviathans that swim alongside, shoals that part, dome limpets, shy lantern moths
- [x] 4.3 Soft push on the saucer (no hull damage), a giant that sits across a hall door for a few seconds
- [x] 4.4 Drawn from `view/relic.lua` with room visibility; specs and a relic game test `tests/game/relicfauna.lua`
      (ctest `game_relicfauna`, `game_relicfauna_seed7`)

## 5. Polish and gate (phase F5)

- [x] 5.1 Budgets measured (work counters, `faunaai_spec` "keeps to its budgets": <= 6 AI decisions per tick, path
      searches <= 4/s, herd < 8 KB); on-foot relic pocket critters moved to 6.2 (later)
- [ ] 5.2 ROADMAP entry; `openspec validate --all --strict`; Lua and C coverage >= 95 %; full ctest with seed-42 replays

## 6. Later (not in this change)

- [ ] 6.1 Planet flora and fauna (design §13), moved to `later-followups` when this change is archived
- [ ] 6.2 Small critters in the short on-foot relic pockets
