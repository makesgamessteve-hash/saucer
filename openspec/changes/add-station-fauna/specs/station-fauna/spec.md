## ADDED Requirements

### Requirement: Station rosters
Every station SHALL get a roster of at least five fauna species drawn from its seed and its hull family or builder civ, with at least one curious, one shy, one small and one giant species, as a pure function of the seed.

#### Scenario: rosters over many seeds
- **WHEN** `tests/lua/fauna_spec.lua` runs "gives every station at least five species with the guarantees"
- **THEN** it passes

#### Scenario: deterministic
- **WHEN** `tests/lua/fauna_spec.lua` runs "is a pure function of the seed"
- **THEN** it passes

### Requirement: Spawning in station areas
Creatures SHALL spawn only in area kinds their species lists as homes, on spots the station's walk collision accepts, without changing the layout or its hash.

#### Scenario: spots
- **WHEN** `tests/lua/fauna_spec.lua` runs "spawns every creature in one of its homes on a free spot"
- **THEN** it passes

### Requirement: Never hostile
Station creatures SHALL never damage, kill or permanently take anything from a player; anything they move or take SHALL come back.

#### Scenario: annoyance only
- **WHEN** `tests/lua/fauna_spec.lua` runs "lists no hostile species"
- **THEN** it passes

### Requirement: Curious and shy behaviour on foot
Each trader station SHALL keep one shared herd in `state.fauna`, made lazily when a player walks the station and dropped when the last one leaves; curious creatures SHALL come closer and shy ones SHALL flee and hide, deterministically.

#### Scenario: shared lazy herd
- **WHEN** `tests/lua/faunaai_spec.lua` runs "is lazy, shared and dropped when the last player leaves"
- **THEN** it passes

#### Scenario: curious and shy
- **WHEN** `tests/lua/faunaai_spec.lua` runs "brings curious creatures closer and keeps them off you" and "sends shy creatures away and into hiding, then out again"
- **THEN** both pass

### Requirement: Annoyances, never harm
Nudges SHALL move a player at most `tune.nudge_max` metres and never into a wall; a blocker SHALL leave a doorway within `tune.block_max` seconds, or sooner when pushed or shooed; snatched credits SHALL come back when the creature is caught, when its drop is picked up, or when the player leaves.

#### Scenario: nudge, block and snatch
- **WHEN** `tests/lua/faunaai_spec.lua` runs "nudges you a little and never into a wall", "blocks a doorway for a while and yields when pushed or shooed" and "snatches a few credits and always gives them back"
- **THEN** they pass

### Requirement: Relic creatures
Every relic station SHALL get a roster of at least five species with a giant, a curious and a shy one, placed in rooms of their home kinds; their poses SHALL be pure functions of the relic's seed, the time and the eye, so they stay inside their room (or across its door) and react to the eye without being stored in the state.

#### Scenario: relic rosters and poses
- **WHEN** `tests/lua/relicfauna_spec.lua` runs "gives every relic at least five species with a giant, a curious and a shy one" and "keeps every creature inside its room and reacts to the eye"
- **THEN** both pass

#### Scenario: render-only
- **WHEN** `tests/lua/relicfauna_spec.lua` runs "draws in the shown rooms only and never touches the state"
- **THEN** it passes

### Requirement: Relic soft push
Leviathans and bale drifters SHALL press the Villa gently aside inside a relic (a capped velocity nudge, never hull damage, never outside a relic), a hall leviathan SHALL lie across its hall's door for at most `LIE` seconds, and dome limpets SHALL ride the saucer's dome while it is near.

#### Scenario: push, lie and ride
- **WHEN** `tests/lua/relicfauna_spec.lua` runs "presses the saucer gently aside inside a relic, never anywhere else" and "lays a leviathan across its hall door for at most LIE seconds, and limpets ride the dome"
- **THEN** both pass

### Requirement: Fauna budgets
A station herd SHALL make at most 6 AI decisions per tick and at most 4 path searches per second, and SHALL stay under 8 KB as plain data.

#### Scenario: work counters
- **WHEN** `tests/lua/faunaai_spec.lua` runs "keeps to its budgets"
- **THEN** it passes
