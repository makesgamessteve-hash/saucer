## MODIFIED Requirements

### Requirement: Tow bill
A Fold Retreat SHALL cost a tow bill by sector danger (40 c, 80 c and 140 c by default), multiplied by 2, 3 or at most 4 for each retreat that follows the last one within 10 minutes. It SHALL be paid from credits first; in a danger-2 or danger-3 sector what the player cannot pay SHALL become tow debt, which half of each later sale repays, and at danger 1 the unpaid part SHALL be waived. The Charge SHALL never be taken, and after a tow it SHALL never be under the Charge of one Tier-1 jump. Nothing else SHALL be taken (hardcore still loses the hold's cargo). The player SHALL be told what was paid and what became debt.

#### Scenario: Broke at danger 2
- **WHEN** a player with 20 c and 100 Charge folds back in a danger-2 sector
- **THEN** they pay 20 c, owe 60 c of tow debt, keep all 100 Charge and keep their banked cargo and Echoes

#### Scenario: Broke at home
- **WHEN** a player with 10 c and 50 Charge folds back in a danger-1 sector
- **THEN** they pay 10 c, owe nothing and keep all 50 Charge

#### Scenario: Tows close together
- **WHEN** a player folds back three times within ten minutes in a danger-1 sector
- **THEN** the bills are 40 c, 80 c and 120 c
