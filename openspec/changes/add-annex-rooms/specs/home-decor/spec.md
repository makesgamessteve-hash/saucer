## MODIFIED Requirements

### Requirement: Annex rooms
A greenhouse, a workshop, a trophy hall, an aquarium, an observatory, a larder and a sauna SHALL each cost one fold anchor. The giant pool SHALL cost two anchors and SHALL be fittable. Refitting a bay SHALL cost one anchor and SHALL NOT refund the old room. An undo of that fit or of an unfurl SHALL put the anchor back. A fitted greenhouse SHALL count as fully lit for the garden light rule. No room SHALL cost credits.

#### Scenario: a greenhouse costs one anchor and is always lit; the pool costs two and can be fitted
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: aquarium, observatory, larder and sauna each cost one anchor
- **WHEN** `tests/lua/annex_rooms_spec.lua` runs its scenario of this name
- **THEN** it passes
