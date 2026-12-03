## ADDED Requirements

### Requirement: Stencil portal and water material
The low-res target SHALL use a packed 24-bit depth and 8-bit stencil attachment. A water material kind SHALL pack a fresnel tint, a scrolling ripple and procedural caustics; the lite profile SHALL drop the caustics and halve the ripple. An oblique near-plane helper SHALL place a portal's clip plane on the door so annex geometry in front of the door is not drawn.

#### Scenario: water packing, the depth-stencil format and an oblique near plane
- **WHEN** `tests/c/test_render_input.c` runs `material_pack_modes` and `portal_oblique_and_depth_stencil`
- **THEN** they pass
