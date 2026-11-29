## ADDED Requirements

### Requirement: Annex rooms
A greenhouse, a workshop and a trophy hall SHALL each cost one fold anchor. Refitting a bay SHALL cost one anchor and SHALL NOT refund the old room. An undo of that fit or of an unfurl SHALL put the anchor back. The giant pool SHALL cost two anchors and SHALL NOT be fittable yet. A fitted greenhouse SHALL count as fully lit for the garden light rule. No room SHALL cost credits.

#### Scenario: a greenhouse costs one anchor and is always lit; the pool costs two and waits
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: the workshop spends a material and the trophy hall keeps a find
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: the bay panel offers the rooms and queues the fit
- **WHEN** `tests/lua/annex_spec.lua` runs its scenario of this name
- **THEN** it passes
