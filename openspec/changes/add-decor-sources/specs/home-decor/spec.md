## ADDED Requirements

### Requirement: Relic decor in a civ's design language
A looted relic SHALL offer one decor piece generated from that civ's design language and a child seed of the site. The same seed SHALL rebuild the same piece. Two civs SHALL NOT produce the same piece from one seed. Pieces from many seeds of one civ SHALL differ. Pocketing SHALL put the piece in the furniture store, and it SHALL be placeable in edit mode. Pocketing the same offer twice SHALL NOT give a second piece.

#### Scenario: the same seed rebuilds the same piece, and two civs differ
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: many seeds of one civ are all different
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: a relic piece and a souvenir are pocketed once
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A relic piece and a souvenir are brought home
- **WHEN** `tests/game/decorgen.lua` runs
- **THEN** it passes

### Requirement: Planet souvenirs and city stalls
A landing on a city world SHALL offer one planet souvenir, and standing at a city SHALL offer that city's stall piece. Each offer SHALL be drawn from its own child seed, so existing loot rolls and trader requests stay unchanged until the player pockets one. A game that never pockets one SHALL NOT gain `p.home.curios`.

#### Scenario: stepping an untouched game does not create p.home.curios
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: relic, landing and stall offers use their own child seeds
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: a city stall is drawn up close and not from far away
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Set bonuses
Three placed pieces of one set in one room SHALL add one Comfort point, once. A fourth piece SHALL NOT add a second bonus. A second piece of the same form SHALL count half, as other furniture does. The Comfort regen rule SHALL stay two percent per point, capped at fifty percent.

#### Scenario: three matching pieces in one room add one comfort
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: a second of the same form counts half, and a fourth piece does not add another bonus
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: the planner lists a pocket, a stored piece and a corner
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes
