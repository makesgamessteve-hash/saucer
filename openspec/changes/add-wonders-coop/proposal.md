## Why

Phase 6 of the endless plane ("Wonders and co-op"). Stations and cities should feel like things are going on that the
player does not understand: strange, visible, some moving, never dangerous. Wonder systems need something big and slow
to find. The bot runs found the second co-op player idle 33 to 37 minutes an hour. A Haven station looked like any
other trader from outside, and the tow debt message was cut off on screen.

## What Changes

- **Going-ons** (`sim/goingons.lua`, drawn by `view/goingons.lua`): every system carries one from its aspect (an ember
  tide, tugs hauling rocks, slow ticking lamps, lights going out, aurora, sweeping beams, shards assembling, storm
  bands, pods drifting toward a Haven) and one from its zone owner's fate (a procession leaving, breathing sacs,
  shadows that are gone when you near, rising halos, eyes that turn to watch you, a two-colour double orbit), round
  the trader station, plus one over the first city. Render only: no state, no collision, no harm.
- **Wonder library**: one wonder per aspect (a star in slow shutters, a rock glyph, a station tethered over a black
  hole, a beacon with one old voice, a frozen fleet, a crystal moon throwing beams, a 1:2:3 orbit chain, a city in a
  storm's eye, a tree moon seeding pods), big and slow, high off to the side of the arrival. The first arrival says
  what it is and its lead: a bearing to the nearest Haven, the signal's bearing, or an aspect's name. Wonder systems
  are tagged WONDER on the map once revealed.
- **A Haven's light**: a green mast and beacon over the station, a wide green ring and orbiting lamps (white once its
  relay is lit), so a Haven reads as one from outside.
- **Co-op roles** (`sim/crew.lua`, `state.crew`, saved; created on first use):
  - Navigator, in the Observatory annex room (players 2 to 4 have one, free, in their first bay): resolves the
    systems past sight (20 s), plots routes of several jumps to the signal, the nearest Haven or a wonder (the map
    tags the next hop ROUTE), tunes the Fold Core for 10% less Charge on the next jump (15 s), and scans for a lead.
    Jobs run while the Navigator stays in the Observatory.
  - Archivist, at the lab bench: files the atlas log's new discoveries for 12 c each.
  - Lookout, from the star map in open space within 3 km: logs the going-ons in sight once each for 25 c.
  - Salvager: in co-op the Drift Gleaning regrows one find every 150 s, up to three.
  - The rail names a co-op player's role.
- The tow debt message is shorter: "Tow bill 80 c: paid 0 c, 80 c is tow debt (owe 80 c; sales repay)."

## Impact

- The seed-42 replays keep their hashes (slice f43ad8d5140ec3cb, coop 9e9041c2b9e051cd): nothing new is in the state
  until a role is used or a co-op party is outside Home.
- Deviations: locales (optional) are not done; Havens post no ferry requests and Haven spacing does not widen in
  hardcore; the Archivist does not name systems; idle minutes in the bot runs were not re-measured (the bots do not
  play the roles yet). A Navigator in the Annex holds their own saucer's fold until they step out, as the Annex
  already did.
