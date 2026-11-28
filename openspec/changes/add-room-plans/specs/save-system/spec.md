## ADDED Requirements

### Requirement: Room plans do not bump the save version
The state version SHALL stay 25. An accepted plan SHALL live only in `p.home.plan`, created on the first accept. A game that never accepts a plan SHALL NOT gain a `p.home` table from this feature, and the seed-42 slice and co-op replays SHALL keep their hashes.

#### Scenario: Stepping an untouched game does not create p.home
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: Undoing the only plan removes p.home
- **WHEN** `tests/lua/plans_spec.lua` runs its scenario of this name
- **THEN** it passes
