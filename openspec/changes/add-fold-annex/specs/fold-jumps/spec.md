## ADDED Requirements

### Requirement: No fold while the Annex is occupied
A fold jump SHALL be refused while the proposer is in an Annex or anyone is in the proposer's Annex. The message SHALL be "Someone is in the Annex".

#### Scenario: folding is refused while someone is in the Annex
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes
