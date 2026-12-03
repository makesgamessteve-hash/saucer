## ADDED Requirements

### Requirement: Seeded station settings
Every sector's trader station SHALL have one of fourteen settings (a moon, a planet, an asteroid belt, a ringed giant's
ring edge, a Trojan cluster, a double ring's gap, a hot Jupiter, a binary planet pair, a tidally locked terminator, a
comet's coma, a nebula's dusty lane, a planet-moon Lagrange point, a rogue planet, a young star's debris disk), chosen
by a seeded per-universe shuffle so the first fourteen sectors all differ, laid out round the station's dock anchor and
never saved.

#### Scenario: Fourteen distinct settings
- **WHEN** `tests/lua/settings_spec.lua` runs "deals every universe a shuffle, so the first fourteen sectors all differ"
- **THEN** it passes

#### Scenario: Pure and unsaved
- **WHEN** `tests/lua/settings_spec.lua` runs "leaves the sector itself untouched (nothing saved, the station where it was)"
- **THEN** it passes

#### Scenario: Rocks clear of the way in
- **WHEN** `tests/lua/settings_spec.lua` runs "gives every setting its bodies, star and air, and keeps rocks clear of the dock, arrival and sites"
- **THEN** it passes

### Requirement: A different star per system
A far sector's star SHALL come from its setting (kind, colour, brightness, glow size and direction; a binary shows its
companion, a rogue planet's sky has none), and the home sector SHALL keep its star.

#### Scenario: Setting stars
- **WHEN** `tests/lua/settings_spec.lua` runs "keeps the home star and gives far sectors their setting's star"
- **THEN** it passes

### Requirement: Nothing of the Villa in your way outside
For an eye outside the Villa's hull only the dome deck's rooms SHALL be drawn, no hull seam SHALL cross the hull
doorway, and no bay crane hook SHALL hang over the pad or the way to the back door.

#### Scenario: Outside the hull
- **WHEN** `tests/lua/settings_spec.lua` runs "draws no lower-deck room, engine or tractor console for an eye outside the hull"
- **THEN** it passes

#### Scenario: Doorway and hooks
- **WHEN** `tests/lua/settings_spec.lua` runs "hangs no crane hook over the pad or the way to the back door"
- **THEN** it passes
