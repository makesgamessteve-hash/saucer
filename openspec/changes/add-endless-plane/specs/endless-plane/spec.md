## ADDED Requirements

### Requirement: A pure endless plane
The universe SHALL be definable as a pure function of the universe seed and integer cell coordinates (32-bit per axis)
on a plane of 10 ly cells with at most one system per cell. The result SHALL NOT depend on a clock, `math.random`,
`pairs()` order or cache contents, and Home (cell 0,0) SHALL exist at the origin in ring 0 with danger 1.

#### Scenario: Known answers
- **WHEN** `tests/lua/plane_spec.lua` runs "matches the known-answer vector (64 stubs and the ring 0-3 hash, seeds 42 and 7)"
- **THEN** it passes

#### Scenario: Caches change speed only
- **WHEN** `tests/lua/plane_spec.lua` runs "is pure: caches only change speed, never results"
- **THEN** it passes

#### Scenario: Endless in play
- **WHEN** `tests/lua/plane_spec.lua` runs "reaches the endless far out: billions of cells per axis, same answer every time"
- **THEN** it passes

### Requirement: Rings and nine aspects
Distance from Home SHALL set a ring (`floor(sqrt(d / 8))`, so rings start at 8, 32, 72, 128, 200 ly) with a strangeness
tier, every 7th ring SHALL be a Veil that blurs the aspects, and the bearing SHALL pick one of nine aspects in the fixed
compass order Ember, Stone, Weight, Hush, Frost, Prism, Abstract, Tide, Verdant, rotated by the seed, fading to even
weights near Home. Danger SHALL stay between 1 and 3.

#### Scenario: Rings and tiers
- **WHEN** `tests/lua/plane_spec.lua` runs "puts rings at 8, 32, 72, 128, 200 ly, tiers on them, and a Veil every 7th ring"
- **THEN** it passes

#### Scenario: Compass
- **WHEN** `tests/lua/plane_spec.lua` runs "walks the nine aspects round the compass in their fixed order, rotated by the seed"
- **THEN** it passes

#### Scenario: Stranger outward
- **WHEN** `tests/lua/plane_spec.lua` runs "grows stranger outward: danger rises by ring and stays capped at 3"
- **THEN** it passes

### Requirement: Always a way on
Every system SHALL have at least one other system within the Tier-1 reach, and a reach query SHALL list the selectable
systems and the dim halo beyond in a fixed order (rows by j, then i).

#### Scenario: Lifelines and reveal
- **WHEN** `tests/lua/plane_spec.lua` runs "gives every system a Tier-1 jump (lifelines), even across voids and far out"
  and "reveals what a Fold Core reaches, plus a dim halo, in a fixed order"
- **THEN** both pass

### Requirement: Alien influence zones
A second field SHALL assign each point on the plane to a civ seat chosen per 120 ly province, shaped by the civ's social
axis, with depth core, march, fringe or dead, contested lenses between two strong civs carrying a history relation, and
a new civ cohort every 6 rings. Zones SHALL be a pure function of the seed and the point.

#### Scenario: Seats and cohorts
- **WHEN** `tests/lua/plane_spec.lua` runs "seats civs in provinces, always round Home, from the roster first and new cohorts further out"
- **THEN** it passes

#### Scenario: Depth and contests
- **WHEN** `tests/lua/plane_spec.lua` runs "shapes zones by depth and contests, with history relations between civs"
- **THEN** it passes

### Requirement: Phase 0 changes no gameplay
Nothing in the game SHALL call the plane in this phase and the state SHALL be unchanged, so the seed-42 slice and
co-op replays keep their hashes.

#### Scenario: Replays
- **WHEN** ctest runs the `replay_*` tests
- **THEN** they pass unchanged
