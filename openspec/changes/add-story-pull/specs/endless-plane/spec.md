## ADDED Requirements

### Requirement: New universes lay the story on the plane
A new game SHALL pin only Home and lay the mystery's spine through plane clue cells; a save without a layout and a game started with `--legacy-pins` SHALL keep the 7 pinned legacy sectors.

#### Scenario: pins Home only; the legacy ids name no system
- **WHEN** `tests/lua/story_pull_spec.lua` runs "pins Home only; the legacy ids name no system; an old layout keeps all 7"
- **THEN** it passes

#### Scenario: a save keeps its layout
- **WHEN** `tests/lua/story_pull_spec.lua` runs "the log, the pages and the pacing director survive a save; a save keeps its layout"
- **THEN** it passes

### Requirement: Clue cells by bearing and ring
The Witness Echo SHALL lie in rings 1 to 2 at most two Tier-1 jumps from Home, the Heart Key in rings 3 to 4 and the Heart in the tuned ring (5 by default), drawn round one story bearing per seed, and the mystery and story SHALL bind to them.

#### Scenario: puts the clue cells on the story's bearing
- **WHEN** `tests/lua/story_pull_spec.lua` runs "puts the clue cells on the story's bearing: clue 2 in rings 1-2, clue 3 in rings 3-4, the Heart in ring 5"
- **THEN** it passes

#### Scenario: binds the mystery and the story
- **WHEN** `tests/lua/story_pull_spec.lua` runs "binds the mystery and the story to those cells; the Heart system's first site is the Heart"
- **THEN** it passes

### Requirement: Beacon cone and signal badge
While the story pulls toward a cell, the star map SHALL draw a beacon cone with the target's ring band, and the rail SHALL show the signal strength (0 outside the cone, rising to 5 at the target), naming the civ that gates the Witness while it does.

#### Scenario: follows the story
- **WHEN** `tests/lua/story_pull_spec.lua` runs "follows the story: nothing in Act I, the Witness, then the Heart Key, then the Heart"
- **THEN** it passes

#### Scenario: draws the cone and the badge
- **WHEN** `tests/lua/story_pull_spec.lua` runs "draws the cone on the map, the badge on the rail, the line on the MSN page and the map list"
- **THEN** it passes

### Requirement: Atlas log and atlas pages
Every discovery (system, site, wonder, clue, civ met, zone border) SHALL be logged once with its tick, and each civ's atlas page SHALL fill with the systems visited in its zones and pay the Xenoarchive's 25 / 50 / 100% rewards.

#### Scenario: logs each discovery once
- **WHEN** `tests/lua/story_pull_spec.lua` runs "logs each discovery once, newest first, and keeps the newest"
- **THEN** it passes

#### Scenario: arriving logs and pages
- **WHEN** `tests/lua/story_pull_spec.lua` runs "arriving logs the system, its civs and the zone border, and grows the zone owner's atlas page"
- **THEN** it passes

#### Scenario: a fold jump pages and rewards
- **WHEN** `tests/lua/story_pull_spec.lua` runs "a fold jump logs and pages through the game, and the pages pay the Xenoarchive's rewards"
- **THEN** it passes

### Requirement: Pacing director
While the story pulls somewhere, the director SHALL inject a signal fragment after 10 quiet minutes and a trader tip after 15, and any discovery SHALL restart the count.

#### Scenario: injects leads after quiet minutes
- **WHEN** `tests/lua/story_pull_spec.lua` runs "injects a signal fragment after 10 quiet minutes and a trader tip after 15; a discovery resets it"
- **THEN** it passes
