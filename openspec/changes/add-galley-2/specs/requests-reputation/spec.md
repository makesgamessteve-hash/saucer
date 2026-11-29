## ADDED Requirements

### Requirement: A trader can ask for a dish
Each trader SHALL have a dish request drawn from its own child seed, separate from the three posted requests. Delivering a matching plated meal SHALL pay at least the minimum request pay and raise reputation by one. The posted request list SHALL NOT change.

#### Scenario: a trader can ask for a plated dish
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes
