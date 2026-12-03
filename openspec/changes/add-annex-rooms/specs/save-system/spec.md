## ADDED Requirements

### Requirement: Annex rooms stay on version 26
The state version SHALL stay 26. New annex rooms and swim progress SHALL live in the existing lazy `p.home.annex` table, or in per-player tables created only when someone swims or scans. Seed-42 slice and co-op replay hashes, including `--materials off`, SHALL be unchanged.

#### Scenario: VERSION stays 26 and a new game still has no annex table
- **WHEN** `tests/lua/annex_spec.lua` runs "a new game has the bedroom fold door and no annex table"
- **THEN** it passes and `game.VERSION` is 26
