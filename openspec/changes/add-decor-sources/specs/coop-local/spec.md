## ADDED Requirements

### Requirement: A guest may place decor
A guest walking a docked host's Villa SHALL pocket relic decor and souvenirs into the host's furniture store and SHALL place them there. The guest's own store SHALL be unchanged. Helm, fold, tractor, lab, trade, hatch and sleep-and-save SHALL stay host-only. Two pockets of the same offer on one tick SHALL use the shared-loot tie-break.

#### Scenario: a guest pockets into the host store and may place it
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: one same-tick pocket wins
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A guest places a relic piece and a souvenir
- **WHEN** `tests/game/decorgen_guest.lua` runs
- **THEN** it passes
