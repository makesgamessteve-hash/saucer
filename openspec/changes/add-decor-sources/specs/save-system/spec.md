## ADDED Requirements

### Requirement: Decor state does not bump the save version
The state version SHALL stay 25. Pocketed relic pieces and souvenirs SHALL live only in `p.home.curios`, created on first pocket, with the piece itself in the furniture store. A game that never pockets one SHALL NOT gain `p.home.curios` from this feature, and the seed-42 slice and co-op replays SHALL keep their hashes.

#### Scenario: stepping an untouched game does not create p.home.curios
- **WHEN** `tests/lua/decorgen_spec.lua` runs its scenario of this name
- **THEN** it passes
