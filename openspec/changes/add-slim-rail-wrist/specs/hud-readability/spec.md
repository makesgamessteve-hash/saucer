## ADDED Requirements

### Requirement: Top rail
A slim rail SHALL always be drawn along the top of the view, at most 13 px high, holding three vitals as bars (charge, shield and hull; on foot the suit and, with the EVA kit, oxygen and fuel), then the credits, the where line and the current nav item. In a compact or split view the nav item SHALL be cut first and then the where line, and no rail text SHALL run past the view's edge.

#### Scenario: The rail at the helm
- **WHEN** `tests/lua/rail_spec.lua` runs its scenario of this name
- **THEN** it passes

#### Scenario: The rail in a narrow or split view
- **WHEN** `tests/lua/rail_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Wrist
A cuff on the left wrist SHALL show a thin strip at rest (two lights and one line) and, when raised, a page with the tabs STAT, NAV, MSN, LOG and HELP. An open panel SHALL lower it. None of this SHALL change the simulation.

#### Scenario: Menu steps through the pages
- **WHEN** `tests/lua/rail_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Raising the wrist
Looking down 0.5 rad or more on foot or walking the saucer SHALL raise the wrist, except at a console, TV, book or stove and in the holodeck or annex. Each Menu press (H / F1) SHALL step lowered, STAT, NAV, MSN, LOG, HELP, lowered. The controls list SHALL be drawn on the HELP page, wrapped and auto-scrolled if it does not fit, never as a full-screen sheet.

#### Scenario: Looking down raises the wrist
- **WHEN** `tests/lua/rail_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Wrist with touch controls
With the touch controls up the raised page SHALL stay clear of them and the strip SHALL be left out.

#### Scenario: Touch controls up
- **WHEN** `tests/lua/rail_spec.lua` runs its scenario of this name
- **THEN** it passes

## MODIFIED Requirements

### Requirement: Message log readability
HUD messages SHALL wrap to the width of their place (the wrist's LOG page, or a toast beside or above the strip), two lines each at most, fold repeats into "(xN)" and show the most urgent first: locks, Clamps, the Warden and Fold Retreats in red, advice in amber. A new message SHALL show as a toast of at most two lines for 3 s while the LOG page is down, and the LOG page SHALL keep the older ones.

#### Scenario: A danger-3 pile-up
- **WHEN** a Clamp warning, the Warden's sighting and two repeats of a pickup arrive together at 1280x720
- **THEN** every line fits on screen, the Warden line comes first and the repeat reads "(x2)"

#### Scenario: Toasts
- **WHEN** `tests/lua/rail_spec.lua` runs its scenario of this name
- **THEN** it passes

### Requirement: Mode hints
Control hints SHALL be those of the current mode (helm, walking the saucer, on foot in a derelict, in a station), shown for a while after the mode changes, as at most two lines docked with the message toasts (beside or above the wrist strip), not as a multi-line block over the view. They SHALL be hidden while the wrist page is raised.

#### Scenario: Leaving the helm
- **WHEN** a player stands up from the helm
- **THEN** the walking hints replace the flying hints

#### Scenario: A short hint toast
- **WHEN** `tests/lua/city2_spec.lua` runs its scenario of this name
- **THEN** it passes
