## ADDED Requirements

### Requirement: Room-plan presets
Each deck SHALL offer room-plan presets in `saucer/plans.lua`. Applying a preset SHALL be the only way to change walls. Furniture SHALL keep moving freely. Helm, engine core, stairs, hatch, stove and lab bench SHALL stay fixed. A preset that would leave a Use station, a door or the hatch unreachable SHALL be refused and SHALL NOT be stored.

#### Scenario: A wide bedroom keeps the helm and the way clear
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A plan that seals a cabin is refused
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Room swap
The bedroom and the bathroom SHALL be swappable as a pair. Swapping SHALL mirror those cabins, their doors and their Use spots. Any other pair SHALL be refused. Swapping twice SHALL put the cabins back.

#### Scenario: Swapping the cabins moves the bed and stays reachable
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Per-room finishes and light tint
A listed room SHALL take one floor material, one wall material and one cabin-light tint from the slots in `saucer/plans.lua`. Those slots SHALL name records in the material library. Clearing a finish SHALL restore that room's stock surfaces. Finishes SHALL NOT move walls.

#### Scenario: Painting and clearing the bedroom
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Plan undo and the planner
Each accepted plan SHALL push the house undo stack. Undo SHALL restore the previous plan. The Home planner SHALL offer the listed presets, the cabin swap, and repainting the room the body is standing in. Two plan requests for the same house on one tick SHALL use the shared-loot tie-break.

#### Scenario: Undo puts the plan back and the planner queues a preset
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes
