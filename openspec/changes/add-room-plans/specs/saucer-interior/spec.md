## ADDED Requirements

### Requirement: Plans are part of the resolved layout
`layout.of(p)` SHALL be the base `saucer/interior.lua` table when that saucer has no moved built-in and no accepted plan. When a plan is accepted, walking collision, Use stations, doors and interior meshes SHALL use the composed layout. Group meshes and door leaves SHALL rebuild for that revision. A Villa with no plan SHALL keep the meshes built at load.

#### Scenario: An untouched saucer shares the base layout table
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A plan rebuilds the bedroom mesh and tints its light
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes
