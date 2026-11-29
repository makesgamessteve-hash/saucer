## ADDED Requirements

### Requirement: Galley state does not bump the save version
The state version SHALL stay 25. Learned recipes, fresh harvests, crocks, plated meals and cookbook claims SHALL live only in `p.home.pantry2`, created on first use. A game that never does those SHALL NOT gain `p.home.pantry2` from this feature, and the seed-42 slice and co-op replays SHALL keep their hashes.

#### Scenario: stepping an untouched game does not create p.home.pantry2
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes
