## ADDED Requirements

### Requirement: Fold anchor
A Fold Anchor SHALL be an item that is not part of the random loot roll and SHALL NOT be sellable. The relic in the home sector, and the first relic every universe places a few folds from home, SHALL always include one. Later relics SHALL include zero, one or two, and far-sector relics SHALL lean toward the high end.

#### Scenario: the first relic out of the home sector always drops one anchor
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes
