## ADDED Requirements

### Requirement: Oven, grill and ferment crock
An oven, a grill and a ferment crock SHALL be furniture placed and moved in edit mode. Placing them SHALL NOT by itself create `p.home.pantry2`. A working crock and a galley meal SHALL be visible on the piece.

#### Scenario: lists twenty ingredients, twenty-five recipes and three stations
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: the galley draws a working crock and a meal on the stove
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes
