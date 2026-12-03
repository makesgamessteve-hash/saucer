## ADDED Requirements

### Requirement: Pets are lazy state
The add-pets change SHALL provide this behaviour. VERSION SHALL stay 26.

#### Scenario: a new game has no pets table and VERSION stays 26
- **WHEN** `tests/lua/pets_spec.lua` runs its scenario of this name
- **THEN** it passes
