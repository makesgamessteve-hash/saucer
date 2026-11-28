## ADDED Requirements

### Requirement: A guest may tend the host's garden
A guest walking a docked host's Villa SHALL plant, water and harvest the host's pots and beds. The harvest SHALL go to the host's pantry. The guest's own Villa and pantry SHALL be unchanged. The guest MAY cook that harvest from the host's pantry. Helm, fold, tractor, lab, trade, hatch and sleep-and-save SHALL stay host-only.

#### Scenario: A guest's harvest is in the host pantry
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A guest cooks the host's harvest
- **WHEN** `tests/game/garden2_guest.lua` runs
- **THEN** it passes
