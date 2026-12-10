## ADDED Requirements

### Requirement: Haven lattice
The plane SHALL hold one Haven per block of cells (3 x 3 out to ring 6, wider beyond), Home being its block's, so a Haven is at most two Tier-1 jumps from any system out to ring 6.

#### Scenario: one Haven per block, one always near
- **WHEN** `tests/lua/havens_spec.lua` runs "puts one Haven in every 3 x 3 block out to ring 6, Home in its own, so one is near everywhere"
- **THEN** it passes

### Requirement: Tow debt and the limp reserve
The unpaid part of a tow bill at danger 2 and up SHALL become tow debt, never Charge; half of each sale SHALL repay it; and a tow SHALL never leave a saucer under the Charge of one Tier-1 jump.

#### Scenario: debt instead of Charge
- **WHEN** `tests/lua/havens_spec.lua` runs "turns the unpaid bill into debt, never Charge; forgives it in home space; half of each sale repays it"
- **THEN** it passes

#### Scenario: a sale repays debt
- **WHEN** `tests/lua/havens_spec.lua` runs "a sale at a trader repays debt"
- **THEN** it passes

### Requirement: The retreat trap is escapable
A solo Fold Retreat outside a Haven SHALL tow the saucer to the nearest Haven, so repeated retreats in danger 2 with no credits on a Tier-1 Fold Core leave it at a Haven, in debt and able to jump.

#### Scenario: the bots' trap
- **WHEN** `tests/lua/havens_spec.lua` runs "is escapable: towed to a Haven, debt instead of Charge, never under one T1 jump, salvage to sell"
- **THEN** it passes

#### Scenario: a co-op party stays together
- **WHEN** `tests/lua/havens_spec.lua` runs "a co-op party stays together at the trader instead of being towed"
- **THEN** it passes

### Requirement: Drift Gleaning, Relay beacons and the return reserve
Every system but Home SHALL hold a sentry-free Drift Gleaning anyone can beam up; docking at a Haven SHALL light its Relay beacon, cutting jumps from or to it by 40%; the rail SHALL mark the Charge needed to reach the last Haven docked at.

#### Scenario: gleaning
- **WHEN** `tests/lua/havens_spec.lua` runs "beams up a Gleaning as cold salvage; Home has none"
- **THEN** it passes

#### Scenario: relays and the way home
- **WHEN** `tests/lua/havens_spec.lua` runs "docking at a Haven lights its relay: jumps from or to it cost 40% less; the rail shows the way home"
- **THEN** it passes

### Requirement: Fold Core T4 to T6
Fold Core tiers 4 to 6 (65, 95 and 140 ly) SHALL each need an aspect part from a wonder (lens, keel, knot), given on the first arrival at a wonder system and used up by the upgrade, and tow debt past its limit SHALL block the upgrade.

#### Scenario: wonder parts gate the tiers
- **WHEN** `tests/lua/havens_spec.lua` runs "needs a wonder's aspect part, which the first arrival at a wonder gives and the upgrade uses up"
- **THEN** it passes
