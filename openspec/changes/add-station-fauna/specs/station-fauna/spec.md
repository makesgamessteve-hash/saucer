## ADDED Requirements

### Requirement: Station rosters
Every station SHALL get a roster of at least five fauna species drawn from its seed and its hull family or builder civ, with at least one curious, one shy, one small and one giant species, as a pure function of the seed.

#### Scenario: rosters over many seeds
- **WHEN** `tests/lua/fauna_spec.lua` runs "gives every station at least five species with the guarantees"
- **THEN** it passes

#### Scenario: deterministic
- **WHEN** `tests/lua/fauna_spec.lua` runs "is a pure function of the seed"
- **THEN** it passes

### Requirement: Spawning in station areas
Creatures SHALL spawn only in area kinds their species lists as homes, on spots the station's walk collision accepts, without changing the layout or its hash.

#### Scenario: spots
- **WHEN** `tests/lua/fauna_spec.lua` runs "spawns every creature in one of its homes on a free spot"
- **THEN** it passes

### Requirement: Never hostile
Station creatures SHALL never damage, kill or permanently take anything from a player; anything they move or take SHALL come back.

#### Scenario: annoyance only
- **WHEN** `tests/lua/fauna_spec.lua` runs "lists no hostile species"
- **THEN** it passes
