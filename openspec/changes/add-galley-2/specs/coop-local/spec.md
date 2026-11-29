## ADDED Requirements

### Requirement: A guest may cook from the host pantry
A guest walking a docked host's Villa SHALL cook and plate from the host's pantry. The harvest of that cooking SHALL stay in the host's house. The guest's own pantry SHALL be unchanged. A recipe the guest learns SHALL be stored on the guest. Everyone docked or visiting SHALL share the meal. Helm, fold, tractor, lab, trade, hatch and sleep-and-save SHALL stay host-only. Two cooks of the same station on one tick SHALL use the shared-loot tie-break.

#### Scenario: a guest cooks and plates into the host pantry
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: one same-tick cook wins
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A guest cooks a new recipe and shares a meal
- **WHEN** `tests/game/galley2_guest.lua` runs
- **THEN** it passes
