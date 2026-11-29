## ADDED Requirements

### Requirement: Guests may use the Annex
A docked guest SHALL be able to enter the host's Annex, unfurl a segment and fit a room. The anchors spent and the rooms fitted SHALL stay on the host. Two fits of the same bay on the same tick SHALL use the loot tie-break, and the loser SHALL be told "That was taken."

#### Scenario: a guest fits the host's bay and spends the host's anchor
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: two fits of one bay on one tick use the loot tie-break
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes
