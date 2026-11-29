## ADDED Requirements

### Requirement: A souvenir stall
Each city SHALL offer one souvenir piece in that civ's design language, from its own child seed, so district loot rolls stay as they were. The stall SHALL be drawn on the market street when the camera is close.

#### Scenario: relic, landing and stall offers use their own child seeds
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: a city stall is drawn up close and not from far away
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes
