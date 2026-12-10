## ADDED Requirements

### Requirement: Civ cohorts
Every `cohort_rings` rings out from Home the plane SHALL be built by a new cohort of civs, each a full roster with its own names and design language, found again from its index or id, and a pure function of the seed; cohort 0 SHALL stay the universe's roster.

#### Scenario: a cohort's roster
- **WHEN** `tests/lua/cohorts_spec.lua` runs "gives every later cohort a full roster of its own, found again by index and id"
- **THEN** it passes

#### Scenario: determinism
- **WHEN** `tests/lua/cohorts_spec.lua` runs "is a pure function of the seed"
- **THEN** it passes

### Requirement: Older and stranger cohorts
Later cohorts SHALL lean older in era and stranger in biology, wear their cohort's look (decay materials and lamp colour), and no two civs of a cohort SHALL share the same material set, shape and social form.

#### Scenario: distinct looks
- **WHEN** `tests/lua/cohorts_spec.lua` runs "makes later cohorts older and stranger, and no two civs look alike"
- **THEN** it passes

### Requirement: Cohort zones and meetings
A later cohort's zones SHALL take their shape from its own civs' axes and its systems SHALL hold its civs; the first visit SHALL say a far cohort built there and the Xenoarchive SHALL list far civs met.

#### Scenario: cohort zones
- **WHEN** `tests/lua/cohorts_spec.lua` runs "shapes a later cohort's zones from its own civs, and puts those civs in its systems"
- **THEN** it passes

#### Scenario: meeting a far cohort
- **WHEN** `tests/lua/cohorts_spec.lua` runs "tells you when you meet a far cohort's builders"
- **THEN** it passes

### Requirement: Visible Veil rings
A Veil system SHALL show curtains in every aspect hue round its station, say "You cross the Veil" on entry and wear VEIL in its rows; the star map SHALL draw the Veil bands round Home.

#### Scenario: the Veil
- **WHEN** `tests/lua/cohorts_spec.lua` runs "shows the Veil in the system, in its message, its rows and on the map"
- **THEN** it passes

### Requirement: Bright wonders
Every wonder SHALL be glazed and ringed over-bright in its own hue so the space fog cannot grey it.

#### Scenario: wonder colour
- **WHEN** `tests/lua/cohorts_spec.lua` runs "glazes and rings every wonder over-bright in its own hue"
- **THEN** it passes

### Requirement: Bounded ruin and city meshes
The renderer SHALL free the meshes of ruin and city sets that have gone unused (keeping every set drawn recently), so a long trip through many systems never runs the engine out of meshes, and a freed set SHALL rebuild identically when needed again.

#### Scenario: a long trip
- **WHEN** `tests/lua/cohorts_spec.lua` runs "frees the meshes of ruins and cities left behind, so many far systems never run the engine out"
- **THEN** it passes
