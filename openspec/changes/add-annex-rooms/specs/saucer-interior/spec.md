## ADDED Requirements

### Requirement: Swimming in the pool
A body standing in a fitted pool's water SHALL swim: movement SHALL be slower than walking, buoyancy SHALL lift the body toward the surface unless the look is down (a dive), and no one SHALL drown. Leaving the water after a short swim SHALL give the Refreshed buff.

#### Scenario: float, dive and leave refreshed
- **WHEN** `tests/lua/annex_rooms_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Bedroom portal
When the bedroom fold door is in view, the renderer SHALL stencil the door quad and draw the Annex through it with an oblique near plane, on a low-res target that has a packed depth-and-stencil attachment. In XR and on the lite materials profile the door SHALL keep the shimmer membrane instead.

#### Scenario: a portal is requested when the door is in view, and lite keeps the membrane
- **WHEN** `tests/lua/annex_view_spec.lua` runs its scenario of this name
- **THEN** it passes
