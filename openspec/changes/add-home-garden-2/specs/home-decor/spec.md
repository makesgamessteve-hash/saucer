## ADDED Requirements

### Requirement: Grow-slot furniture
A pot (1 slot), a planter (2) and a hydroponic rack (4, waters itself) SHALL be furniture placed and moved in edit mode. What they grow SHALL live in `p.home.pots`, created only when someone plants, composts or pockets a seed. The four garden beds SHALL keep their saved shape and their watered-time growth.

#### Scenario: An empty pot does not store pots, and a planted one does
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: The four beds still ripen a watered Glowmoss
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Light joins water
A plant SHALL grow only while it is watered, or while it sits in a hydroponic rack. The dome deck and the tractor window SHALL count as full light. The lower deck SHALL count as dim, and a dim plant SHALL grow at half speed, unless a grow lamp is within range, the room's cabin lights are set, or the plant is in a greenhouse. Moving a lamp or a pot SHALL freeze growth at the light it had.

#### Scenario: Dim growth, then a lamp, then a ripe plant
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: Cabin lights count, and a move does not rewrite the time already passed
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Compost
One kitchen scrap SHALL make one compost. Compost worked into a plant SHALL make later growth 25% faster. Compost and growth SHALL be computed from the sim clock. The step SHALL NOT walk the pots.

#### Scenario: A scrap makes the next stretch a quarter faster
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Twelve species and where seeds come from
There SHALL be twelve species with distinct looks. Some SHALL be perennial. A ripe plant SHALL stock the pantry, pet crumbs or a dried bouquet, and that pantry stock SHALL be cookable. Seeds SHALL be pocketed from a landing's flora, a looted relic vault and a city market, each from its own child seed, and bought at a trader. Pocketing the same offer twice SHALL NOT give a second packet.

#### Scenario: Flora, a vault seed and a market seed are pocketed once
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: A harvested ingredient is cooked
- **WHEN** `tests/game/garden2.lua` runs
- **THEN** it passes

### Requirement: Same-tick garden grabs
Two plant, water, harvest, feed or pocket requests for the same host slot on one tick SHALL use the shared-loot tie-break. The loser SHALL be told it was taken.

#### Scenario: One same-tick grab wins
- **WHEN** `tests/lua/garden_spec.lua` runs its scenario of this name
- **THEN** it passes
