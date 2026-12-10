## ADDED Requirements

### Requirement: Systems addressed by plane cell
Every system SHALL have a stable integer id: the 7 legacy sectors keep ids 1 to 7 and are pinned to plane cells next to
their parents (Home on cell 0,0), and every other system's id SHALL encode its cell, so that resolving an id needs only
the universe seed.

#### Scenario: Legacy pins
- **WHEN** `tests/lua/planegame_spec.lua` runs "pins the 7 legacy sectors next to their parents, Home on 0,0"
- **THEN** it passes

#### Scenario: Cell ids
- **WHEN** `tests/lua/planegame_spec.lua` runs "gives every other system an id that encodes its cell"
- **THEN** it passes

### Requirement: Folding by reach
A fold SHALL be allowed to any system within the Fold Core tier's reach in light years (T1 18, T2 30, T3 45), and
reach queries SHALL list systems nearest first in a fixed order.

#### Scenario: Reach
- **WHEN** `tests/lua/planegame_spec.lua` runs "reaches by light years: nearest first, the Fold Core tier sets how far"
- **THEN** it passes

### Requirement: Atlas revealed on arrival
The state SHALL keep an atlas of revealed and visited systems. At the start the systems round Home SHALL be revealed;
a system SHALL be generated on the first jump to it, and on arrival every system within the party's best reach plus a
halo SHALL be revealed and the crew told how many are new. The atlas SHALL be stored as sorted run-length rows.

#### Scenario: Start
- **WHEN** `tests/lua/planegame_spec.lua` runs "reveals Home's neighbourhood at the start and puts the plane's hash in the state"
- **THEN** it passes

#### Scenario: Fold and reveal
- **WHEN** `tests/lua/planegame_spec.lua` runs "folds to a plane system: generated on the first jump, the new frontier revealed on arrival"
- **THEN** it passes

#### Scenario: Rows
- **WHEN** `tests/lua/planegame_spec.lua` runs "keeps the atlas as sorted run-length rows"
- **THEN** it passes

### Requirement: Pannable star map
The map panel SHALL list the known sectors and then the nearest systems in reach, and the star map SHALL centre on the
system under the panel cursor, colour revealed systems by aspect and offer Reach and Region zoom levels.

#### Scenario: Rows and zoom
- **WHEN** `tests/lua/planegame_spec.lua` runs "lists the known sectors, then the nearest systems; the zoom row steps the star map"
- **THEN** it passes

#### Scenario: Map
- **WHEN** `tests/lua/planegame_spec.lua` runs "draws the star map round the cursor's system, coloured by aspect"
- **THEN** it passes

### Requirement: VERSION 27 saves and migration
Saves SHALL carry the atlas at VERSION 27, and a VERSION 26 save SHALL load with its 7 sectors pinned and Home, its
visited sectors and its current sector in the atlas.

#### Scenario: Save and migrate
- **WHEN** `tests/lua/planegame_spec.lua` runs "saves the atlas and migrates a VERSION 26 save with its sectors pinned"
- **THEN** it passes

### Requirement: One plane per session and projected replays
The hashed state SHALL include the plane's hash so that peers on different planes desync at the first hash check.
The engine SHALL accept `--hash-skip KEYS` to project top-level state keys out of the state hash (and `NAME=N` to
set an integer), and the VERSION 26 seed-42 recordings SHALL replay with every checkpoint matching under
`--hash-skip atlas,plane_hash,version=26`.

#### Scenario: Projected slice replay
- **WHEN** the ctest `replay_slice_seed42_v26_projected` runs
- **THEN** it passes

#### Scenario: Projected co-op replay
- **WHEN** the ctest `replay_coop_seed42_v26_projected` runs
- **THEN** it passes
