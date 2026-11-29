## ADDED Requirements

### Requirement: State version 26 and a lazy Annex
The state version SHALL be 26. Annex progress SHALL live only in `p.home.annex`, created on the first visit or the first anchor spent. A missing `p.home.annex`, including when a version 25 save is loaded, SHALL mean the free stub. The live visit SHALL NOT be saved. Seed-42 slice and co-op replays SHALL be re-recorded for this version.

#### Scenario: a version 25 save with no annex table is the free stub
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes
