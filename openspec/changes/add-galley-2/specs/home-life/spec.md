## ADDED Requirements

### Requirement: Learned recipes and galley stations
The stove SHALL keep its six recipes. Nineteen further recipes SHALL be learned before they can be cooked, including a cuisine for the Velari, the Oquun, the Brann and the Lumen. Ingredients SHALL carry tags, and a recipe MAY ask for any ingredient of a tag. An oven and a grill SHALL cook their recipes more slowly than the stove and SHALL give buffs no stronger than the stove's. At most two meal buffs SHALL be applied from one serving.

#### Scenario: lists twenty ingredients, twenty-five recipes and three stations
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: tags match any fruit, and a missing spice is named
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: a learned recipe can be cooked, plated and served
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: at most two meal buffs, and a docked guest shares them
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Home-grown quality
A harvest noted as fresh SHALL make a meal cooked from it last longer. The buff multipliers themselves SHALL stay as they are.

#### Scenario: a fresh harvest lengthens a meal and does not raise the buff
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Ferment crocks
A ferment crock SHALL turn ingredients into a pantry good over sim minutes. The step SHALL NOT advance a crock. A crock that is still working SHALL NOT be packed away.

#### Scenario: a crock finishes on the clock, not on the tick
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: a fermenting crock cannot be packed away
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Recipe discovery
A cookbook on the shelf, the station bar, a city market and a looted relic SHALL each be able to teach a recipe. The first time a learned recipe is cooked it SHALL be written into the cook's shelf. Knowledge SHALL belong to the cook.

#### Scenario: a cookbook, a bar, a market and a relic teach a recipe
- **WHEN** `tests/lua/cooking_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: A new recipe in play
A solo game SHALL place galley furniture, cook a learned recipe and serve a plated course without raising the state version.

#### Scenario: A learned recipe is cooked and a course is served
- **WHEN** `tests/game/galley2.lua` runs
- **THEN** it passes
