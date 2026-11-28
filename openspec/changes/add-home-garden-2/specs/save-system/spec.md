## ADDED Requirements

### Requirement: Garden pots do not bump the save version
The state version SHALL stay 25. Pot, compost and pocketed-seed state SHALL live only in `p.home.pots`, created on first use. A game that never plants, composts or pockets a seed SHALL NOT gain `p.home.pots` from this feature, and the seed-42 slice and co-op replays SHALL keep their hashes. The four beds SHALL stay in `p.decor.garden`.

#### Scenario: Stepping an untouched game does not create p.home.pots
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes
