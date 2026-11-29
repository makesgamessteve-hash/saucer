## ADDED Requirements

### Requirement: A planet souvenir
A saucer landed on a city world SHALL be able to pocket one souvenir from that body. The souvenir SHALL be chosen from its own child seed, so the flora roll is unchanged. It SHALL NOT be offered while the saucer is in flight.

#### Scenario: relic, landing and stall offers use their own child seeds
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: a relic piece and a souvenir are pocketed once
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes
