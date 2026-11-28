## ADDED Requirements

### Requirement: A guest may apply a room plan
A guest walking a docked host's Villa SHALL apply room plans, swap the cabins and set finishes on the host's `p.home.plan`. The guest's own Villa SHALL be unchanged. Picked-up goods SHALL still stay in the host's house. Helm, fold, tractor, lab, trade, hatch and sleep-and-save SHALL stay host-only.

#### Scenario: A guest's plan is stored on the host
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A guest walks the host's swapped cabin
- **WHEN** `tests/game/plans_guest.lua` runs
- **THEN** it passes
