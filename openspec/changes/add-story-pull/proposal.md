## Why

Phase 4 of the endless plane ("Story and pull"). The mystery still ran along the 7 hand-pinned legacy sectors, so it
ignored the plane, and players stalled on clue 2 with nothing pulling them toward it. Steve's default: the Heart sits
in ring 5, about 3 to 5 hours of play.

## What Changes

- **New universes are laid on the plane** (`state.layout = "plane"`): only Home is pinned (cell 0,0); the legacy ids
  2 to 7 name no system. Saves from before this change (no `layout` in the record) and `--legacy-pins` keep the 7
  pinned sectors and the old spine. `sim/galaxy.lua` gains `use`, `layout`, `reset_layouts`; `game.rebuild` brings a
  restored state's layout back.
- **Clue cells by bearing and ring** (`sim/beacon.lua`, tuning in `galaxy/story.lua`): one story bearing per seed. The
  Witness Echo waits in a city system of a civ's zone in rings 1 to 2, at most 2 Tier-1 jumps from Home; the Heart
  Key in rings 3 to 4 within one aspect wedge of the bearing; the Heart in ring 5 (tunable), in dead or ancient space
  where one lies there. Each pick relaxes its wishes in a fixed order so every seed gets all three. The Heart system's
  first site is the Heart. `galaxy.generate(...).spine` runs Home, clue 2, clue 3, Heart, so `sim/mystery.lua` and
  `sim/story.lua` follow it unchanged.
- **Beacon cone and signal badge**: the star map draws a cone from Home (±20°, the target's ring band, a jittered
  centre) and the target's diamond once the signal reads 4 or the cell is revealed; the rail shows `SIG` with 0 to 5
  bars; the MSN page and the map list show `SIGNAL n/5 BRG nnn Rn`, and while the Witness's translation gate blocks,
  which civ (and whether you have met it).
- **Atlas log** (`state.atlas_log`, saved): systems, sites, wonders, clues, civs met and zone borders crossed, each
  logged once with its tick (the newest 64 kept). **Atlas pages**: each civ's page fills with the systems visited in
  its zones (12 for 100%) and pays the Xenoarchive's 25 / 50 / 100% rewards; the Xenoarchive panel shows the pages and
  the newest log entries.
- **Pacing director** (`sim/pacing.lua`, `state.pacing`, saved): while the story pulls somewhere, 10 quiet minutes
  give a signal fragment, 15 a trader tip naming the target, its distance and bearing.
- Engine: `--legacy-pins` puts `legacy_pins` in the init context.

## Impact

- Replays: a new game's mystery echoes, story beats and `layout` key moved on purpose, so both seed-42 replays were
  re-recorded. The add-zones-planner recordings are kept as `tests/fixtures/replays/*_zones.srep` and replay to their
  hashes with `--legacy-pins --materials off --hash-skip atlas_log,pacing`: nothing else drifted.
- `game_widerdark` (the old spine played end to end) runs with `--legacy-pins`; specs of legacy sector content use the
  legacy layout.
- Deviations: Home stays pinned (Act I is unchanged by design); the Witness trader request and the Haven request with
  a bearing are a trader tip until Havens arrive (Phase 5).
