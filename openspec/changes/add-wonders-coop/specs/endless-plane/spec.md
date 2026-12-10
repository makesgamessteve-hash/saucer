## ADDED Requirements

### Requirement: Going-ons
Every system SHALL carry harmless moving going-ons near its trader station (one from its aspect, one from its zone owner's fate) and over its first city; they SHALL be drawn as a pure function of the system, the clock and the eye, never changing the state.

#### Scenario: going-ons everywhere
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "gives every system a going-on from its aspect and one from its zone's fate, all with poses"
- **THEN** it passes

### Requirement: Wonder library
A wonder system SHALL show its aspect's wonder, big and slow, away from the arrival point, and its first arrival SHALL say what it is and give a lead.

#### Scenario: a wonder and its lead
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "draws a wonder big and slow far off in a wonder system, with a lead, and never touches the state"
- **THEN** it passes

### Requirement: A Haven seen from outside
A Haven's station SHALL carry a light that marks it as a Haven from outside, white once its Relay beacon is lit.

#### Scenario: the Haven's light
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "marks a Haven station from outside with its light, white once its relay is lit"
- **THEN** it passes

### Requirement: Co-op roles
Co-op players SHALL have work while player 1 flies: a Navigator console in the Observatory annex room (free for players 2 to 4) that resolves systems past sight, plots routes of several jumps and tunes the Fold Core; an Archivist's survey filing at the lab bench; a Lookout's logging of going-ons from the map; and a Drift Gleaning that regrows in co-op.

#### Scenario: the Navigator's room
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "gives players 2 to 4 a free Observatory whose console is the Navigator's"
- **THEN** it passes

#### Scenario: resolve and tune
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "resolves the systems past sight and tunes the Fold Core while the Navigator stays at the Observatory"
- **THEN** it passes

#### Scenario: routes
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "plots a route of several jumps and drops each hop as it is flown"
- **THEN** it passes

#### Scenario: Archivist and Lookout
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "files new discoveries at the lab (Archivist) and logs going-ons from the map (Lookout), once each"
- **THEN** it passes

#### Scenario: Salvager
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "regrows the Drift Gleaning in co-op only (the Salvager's field), up to three finds"
- **THEN** it passes

### Requirement: Short tow debt message
The tow debt message SHALL fit the message box's two lines.

#### Scenario: two lines
- **WHEN** `tests/lua/wonders_coop_spec.lua` runs "says the tow debt in two short lines"
- **THEN** it passes
