## Why

Phase 1 of the endless universe on a plane (concept Page "Saucer: an endless universe on a plane"): put the Phase 0
plane under the running game. The party folds by light years to any system its Fold Core reaches, the star map shows
what has been revealed and pans with the cursor, and old saves keep working.

## What Changes

- **Sector ids become coordinate keys** (`sim/galaxy.lua`): ids stay integers. The 7 legacy sectors keep ids 1-7 and
  are pinned to plane cells next to their parents (Home on cell 0,0); every other system's id encodes its cell
  (`#legacy + 1 + (zigzag(i) << 24 | zigzag(j))`, valid for |i|, |j| < 2^23). `galaxy.sector(seed, id)` resolves both
  kinds; plane systems are built from their Phase 0 stub on first use (memoised, bounded).
- **Reach replaces links and hops**: Fold Core tiers gain `reach` (T1 18, T2 30, T3 45 ly); a jump is allowed when
  the target is within reach. The map panel lists the known sectors, then the 8 nearest systems in reach.
- **The atlas** (`sim/atlas.lua`, new): `state.atlas` keeps revealed and visited systems as sorted run-length rows.
  At the start everything round Home is revealed; on arriving at a system (the jump tick) everything within the
  party's best reach plus a 10 ly halo is revealed, and the crew is told how many new systems are in sight. A system
  is generated on the first jump to it.
- **A pannable star map** (`view/map.lua`): centred on the system under the panel cursor (moving the cursor pans it),
  revealed systems coloured by aspect and dimmed until visited, the reach ring, the jump line and party markers;
  a "Map zoom" row steps Reach (40 ly) and Region (120 ly).
- **VERSION 27**: saves carry the atlas; a VERSION 26 save is migrated with its 7 sectors pinned (Home, every visited
  sector and the current one revealed and visited).
- **Same plane for every peer**: `state.plane_hash = plane.hash(seed)` is part of the hashed state, so a peer on a
  different plane fails the first lockstep hash check. (The C HELLO keeps checking the API and modset hash.)
- **Replay projection** (`--hash-skip KEYS`, C): drops listed top-level keys from the state hash, and `NAME=N` sets an
  integer value. The VERSION 26 seed-42 recordings are kept as fixtures and replayed with
  `--hash-skip atlas,plane_hash,version=26`: every 60-tick checkpoint matches (slice 11616 ticks `60489a9830736999`,
  co-op 2930 ticks `259aeb6bf4a32967`). The live replays are re-recorded (slice `396b6688c845bafb`,
  co-op `7f8350c57eb5b2fa`).

## Pins in new universes (deferred to Phase 4)

The concept wants new universes pin-free, with pins only for migrated saves. New universes still pin the 7 legacy
sectors because the game depends on them: the mystery's Acts II and III place the Witness Echo, the Heart Key and
the Heart on the legacy spine (`sim/mystery.lua`, `galaxy.spine`), the story's sector beats read `galaxy.sectors`
(`sim/story.lua`), and alien cities, relic siblings and the sector settings use legacy ids. The pins in new
universes are removed in Phase 4, when the clue targets move onto the plane (Heart in ring 5).

## Impact

- Specs: `endless-plane` (ADDED requirements for the game on the plane)
- Code: `sim/atlas.lua` (new), `sim/galaxy.lua`, `sim/game.lua`, `sim/save.lua`, `sim/sector.lua`, `sim/trade.lua`,
  `sim/requests.lua`, `view/map.lua`, `view/hud.lua`, `view/rail.lua`, `data/base/galaxy/galaxy.lua`,
  `engine/src/core/sx_engine.{c,h}`
- Tests: `tests/lua/planegame_spec.lua` (new), VERSION 27 in existing specs and game tests, the projected v26 replay
  tests; tool `tools/shots/plane_map.lua`
