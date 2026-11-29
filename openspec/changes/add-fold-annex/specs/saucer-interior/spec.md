## ADDED Requirements

### Requirement: Bedroom fold door
The Villa base layout SHALL include a narrow fold door beside the bedroom wardrobe from the first moment of a new game, with a nav link so a scripted walk can reach it. Use, or walking into the opening, SHALL move the body into the Annex with the same relative pose. Walking back SHALL return the body to the bedroom side of the door.

#### Scenario: a new game has the bedroom fold door and no annex table
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: the first visit explains the fold, and the way back keeps the pose
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: walking into the membrane enters, and walking back leaves
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Annex corridor
With no anchors the Annex SHALL be one free 8 m segment, two sealed side bays, and a shimmer past the steady end. Walking into the shimmer SHALL be refused with "The fold isn't steady past here." One fold anchor SHALL unfurl one more segment. The segment mesh SHALL be a repeatable recipe.

#### Scenario: the shimmer stops you until an anchor unfurls a segment
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: builds a stable segment recipe and a shimmer
- **WHEN** `tests/lua/annex_view_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: draws the stub, the shimmer, the ghosts and a fitted greenhouse
- **WHEN** `tests/lua/annex_view_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: draws the bedroom membrane from the Villa
- **WHEN** `tests/lua/annex_view_spec.lua` runs its scenario of this name
- **THEN** it passes
