## ADDED Requirements

### Requirement: Zones across the plane
Influence zones SHALL cover most plane systems (dead space under 20% within 250 ly of Home in the tested universes), keeping contested borders, some dead space and a few ancient zones whose civ is gone, never round Home.

#### Scenario: puts most systems inside a zone, with contested borders and
- **WHEN** `tests/lua/zones_spec.lua` runs "puts most systems inside a zone, with contested borders and a few dead and ancient zones"
- **THEN** it passes

### Requirement: Names follow the look
A plane system's name mark SHALL be the mark of the aspect its star, setting, look and hazard come from (C for the commons).

#### Scenario: names a system by the aspect that drives its look
- **WHEN** `tests/lua/zones_spec.lua` runs "names a system by the aspect that drives its look"
- **THEN** it passes

### Requirement: A site planner
A plane system's sites SHALL come from a pure plan: the zone owner's hub station (a neighbour's or a free trader's in dead or ancient space), 2 to 5 derelicts drawn by influence with an anchor in the setting that sets where they sit, a body city whose body follows the setting, and a relic, with chances by zone depth. The legacy sectors SHALL be built as before.

#### Scenario: plans the hub, the derelicts, a city in the setting's body a
- **WHEN** `tests/lua/zones_spec.lua` runs "plans the hub, the derelicts, a city in the setting's body and a relic from the zone"
- **THEN** it passes

#### Scenario: builds a plane locale from its plan, the hub's station weari
- **WHEN** `tests/lua/zones_spec.lua` runs "builds a plane locale from its plan, the hub's station wearing its blueprint"
- **THEN** it passes

### Requirement: No two stations of a species alike nearby
Each station SHALL have a blueprint number (3i + 7j + 11 civ) mod 61 that never repeats for one species within 4 cells, and its hull SHALL wear a palette that differs for every blueprint.

#### Scenario: never repeats a species' blueprint within 4 cells
- **WHEN** `tests/lua/zones_spec.lua` runs "never repeats a species' blueprint within 4 cells"
- **THEN** it passes

#### Scenario: builds a plane locale from its plan, the hub's station weari
- **WHEN** `tests/lua/zones_spec.lua` runs "builds a plane locale from its plan, the hub's station wearing its blueprint"
- **THEN** it passes

### Requirement: Relic siblings on the plane
A plane relic's siblings SHALL be the same species' relics within 4 cells that rank lower by hash.

#### Scenario: makes relic siblings the same species' relics nearby that ra
- **WHEN** `tests/lua/zones_spec.lua` runs "makes relic siblings the same species' relics nearby that rank lower"
- **THEN** it passes

### Requirement: Zones on the map
The map SHALL offer a Zones view colouring revealed systems by their zone's civ and depth, striping contested borders, marking dead and ancient zones, and SHALL name the zone of the focus and of the current system.

#### Scenario: shows the zones on the map and names the zone you are in
- **WHEN** `tests/lua/zones_spec.lua` runs "shows the zones on the map and names the zone you are in"
- **THEN** it passes

### Requirement: Projected Phase 2 replays
The VERSION 27 seed-42 recordings from before the zone change SHALL replay with every checkpoint matching when only the plane's hash in the state is set back to its old value.

#### Scenario: Slice
- **WHEN** the ctest `replay_slice_seed42_v27_projected` runs
- **THEN** it passes

#### Scenario: Co-op
- **WHEN** the ctest `replay_coop_seed42_v27_projected` runs
- **THEN** it passes
