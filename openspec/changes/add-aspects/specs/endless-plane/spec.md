## ADDED Requirements

### Requirement: Aspects shape a system
A plane system with an aspect SHALL take its star and setting from that aspect's weights, and its worlds, sky, air and
open-space music SHALL take the aspect's look, more strongly the purer and further out it is. Home, the legacy sectors
and the commons near Home SHALL have no aspect and look as before.

#### Scenario: No aspect near Home
- **WHEN** `tests/lua/aspects_spec.lua` runs "gives Home, the legacy sectors and the commons no aspect"
- **THEN** it passes

#### Scenario: Star and setting
- **WHEN** `tests/lua/aspects_spec.lua` runs "draws a far system's star and setting from its aspect, and scales its hazard with the ring"
- **THEN** it passes

#### Scenario: Tint
- **WHEN** `tests/lua/aspects_spec.lua` runs "tints a far system's worlds, sky and air, and leaves Home's setting as it was"
- **THEN** it passes

#### Scenario: Going-ons
- **WHEN** `tests/lua/aspects_spec.lua` runs "draws each aspect's going-on in the sky, and tints the nebulae"
- **THEN** it passes

#### Scenario: Music and metal
- **WHEN** `tests/lua/aspects_spec.lua` runs "plays the aspect's mood in space and reflects its sky on metal"
- **THEN** it passes

### Requirement: Mild aspect hazards
Where hazards are on (the default), heat, cold and gravity systems SHALL apply a mild, visible effect that grows with
the ring and is halved in a Veil: heat speeds Charge and slows shields, cold slows both, gravity drains Charge in
open space and heavies a body city's pull. Danger SHALL stay capped at 3 and the crew SHALL be told on arrival.

#### Scenario: Factors
- **WHEN** `tests/lua/aspects_spec.lua` runs "turns heat, cold and gravity into mild factors, and only those three"
- **THEN** it passes

#### Scenario: In play
- **WHEN** `tests/lua/aspects_spec.lua` runs "slows Charge and shields in the cold, drains Charge in a gravity well, and says so on arrival"
- **THEN** it passes

#### Scenario: Cities
- **WHEN** `tests/lua/aspects_spec.lua` runs "makes a body city's pull heavier in a gravity well"
- **THEN** it passes

### Requirement: Readable systems map
The map panel SHALL be titled SYSTEMS and its "Here" line SHALL fit one line.

#### Scenario: Map
- **WHEN** `tests/lua/aspects_spec.lua` runs "keeps the map readable: one header line, a thicker reach ring"
- **THEN** it passes

### Requirement: The hash is unchanged
Aspects SHALL add nothing to the state, so the seed-42 slice and co-op replays keep their hashes.

#### Scenario: Replays
- **WHEN** the ctests `replay_slice_seed42` and `replay_coop_seed42` run
- **THEN** they pass
