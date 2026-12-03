## ADDED Requirements

### Requirement: Guests may care for the host's pets
The add-pets change SHALL provide this behaviour. VERSION SHALL stay 26.

#### Scenario: a docked guest feeds and plays, and cannot take a pet home
- **WHEN** `tests/lua/pets_spec.lua` runs its scenario of this name
- **THEN** it passes
