# Station flora and fauna: implementation plan

Status: plan (2026-12-11). Branch `station-fauna-plan` from main `ccf9bab`. Not merged.

## 1. Goals and non-goals

- Every space station has life: **at least 5 species** (fauna; flora comes on top), each with its own behaviour.
- Creatures are **curious** (come closer) or **shy** (run, hide), with quirks that make them an **annoyance, never a
  danger**: no damage, no death (player or creature), no permanent loss, no fail state, never trapped.
- Sizes from a 5 cm mote to giants that fill a 20 m hangar, a 50 m shaft or a 480 m heart hall.
- Stations first. Planets later (§13), not built now.

## 2. Where the life goes

| Station kind | How you are there | Spaces (existing code) |
|---|---|---|
| Trader station (`sim/stationgen.lua`) | on foot (`p.mode = "foot"`, `p.station`) | arrival / far hangar (36-40 m, 20 m high), concourse spine, market hall (11 m high), bar, passages |
| Alien wing of a trader station (same layout, `a.wing`) | on foot | atrium, shaft (36-54 m high), brood hall, garden, shrine, wing passages |
| Relic station (`sim/relicgen.lua`) | flying the Villa; short on-foot pockets | maw, halls, trunks, shafts, passages, chambers, reliquary, heart hall (480 x 160 x 480 m) |

Each species lists the area / room kinds it lives in (`homes`). A station's roster only takes species that have a home in
that station.

## 3. Species roster (defaults, all moddable in `data/base/station/fauna.lua`)

Temperament: **C** curious, **S** shy. Size class: tiny < 0.1 m, small < 0.5 m, medium < 2.5 m, big < 8 m, giant >= 8 m.

### 3.1 Fauna on foot (trader stations and alien wings)

| id | name | size | temper | quirk | homes |
|---|---|---|---|---|---|
| lint_motes | Lint motes | tiny swarm (40 x 5 cm) | C | swarm: a cloud that circles your head, scatters when you sprint | concourse, market, bar, passages |
| pipe_skitter | Pipe skitter | small 0.25 m, six legs | S | flees along the wall base and dives into a vent when you come within 5 m | concourse, passages, hangars, wing passages |
| glint_pip | Glint pip | small 0.35 m hopper | C | snatch: lifts 1-5 credits, hops off; drops them after 20 s or when caught; refunded if you leave | market, bar, concourse |
| bulb_snail | Bulb snail | small 0.2 m, glowing shell | S | perch on walls and pillars; dims and pulls in when you are near | bar, passages, garden, brood |
| vent_gull | Vent gull | medium 0.9 m wingspan | C | follow: trails you at 3 m, perches on stalls, squawks | hangars, market, concourse |
| mop_hound | Mop hound | medium 1.1 m shaggy | C | nudge: bumps you, a 0.3-0.6 m shove; Use pets it | concourse, market, hangars |
| stilt_wader | Stilt wader | medium 2.4 m tall stilts | S | flee at 9 m, high-steps away over benches | atrium, garden, hangars |
| ledge_sloth | Ledge sloth | big 4 m | C | block: sits in a doorway for at most 12 s; push into it 1.5 s or Use to shoo | passages, bar, wing passages |
| bale_drifter | Bale drifter | big 5 m floating sac | C | drifts toward you, bounces you softly | hangars, atrium, market |
| hangar_ray | Hangar ray | **giant** 18 m wingspan | C | glides 8-16 m up, dips to look at you, its gust nudges you | hangars, atrium |
| spire_eel | Spire eel | **giant** 40 m long | S | coils up the shaft walls, slides up out of sight when you look | shaft, brood |

### 3.2 Fauna in relic stations (flown in the Villa)

| id | name | size | temper | quirk | homes |
|---|---|---|---|---|---|
| dome_limpet | Dome limpet | small 0.8 m | C | perch on the dome glass and ride along until you turn hard | trunks, passages, halls |
| lantern_moths | Lantern moths | tiny swarm | S | scatter from the saucer's lights, regroup behind | trunks, shafts, chambers |
| trunk_shoal | Trunk shoal | small swarm (60 fish) | S | parts round the saucer and closes behind it | trunks, passages |
| hall_leviathan | Hall leviathan | **giant** 60-120 m | C | swims alongside, turns an eye to you; may lie across a hall door for at most 10 s; soft push | halls, the heart |
| spire_eel | Spire eel (relic form) | **giant** 40 m | S | as above, in relic shafts | shafts |
| bale_drifter | Bale drifter | big | C | as above, soft bounce off the hull | halls, chambers |

### 3.3 Flora (render-only, never in the state)

| id | name | size | reaction | homes |
|---|---|---|---|---|
| moss_curtain | Moss curtain | 2-6 m hanging | parts when you walk through | passages, bar, trunks |
| lamp_lily | Lamp lily | 0.6 m | shy: closes and dims within 3 m | garden, brood, market corners |
| reach_vine | Reach vine | 3 m | curious: curls toward you | atrium, garden, wing passages |
| puff_cap | Puff cap | 0.4 m clusters | puffs spores when you pass | hangar corners, brood, chambers |
| frond_tree | Frond tree | **giant** 20-40 m | slow sway, light through the fronds | atrium, garden, halls, the heart |
| glass_kelp | Glass kelp | 8-15 m strands | sways in the saucer's wake | shafts, halls |

### 3.4 Variation by station

- **Hull family** (trader stations: coral, crystal, spiral, shells) tints and skins every species (coral: soft pinks, polyps;
  crystal: facets, glassy; spiral: banded coils; shells: chalky plates) and weights the draw (crystal favours glassy
  species, coral favours soft ones).
- **Builder civ** (relics) gives the palette from the civ's materials and weights by its domains; a civ's body scale
  scales the giants (0.8-1.3).
- Two stations of the same family get different rosters (seed), and within a station each individual has a small size
  and hue jitter (+-12 %).

## 4. Roster rules (defaults)

- Trader station: **5 species** (6 when it has an alien wing of 6+ chambers). Relic: 5 species.
- Guarantees: at least one curious, one shy, one tiny/small, one big/giant; at most one snatcher, at most one blocker.
- Picks are weighted draws from `saucer.rng` with child seed `seed_child(station_seed, "fauna", 1)`; the layout's own
  streams are untouched, so layouts and hashes are as before.
- Counts per species: tiny swarms 1-2 swarms, small 3-6, medium 2-4, big 1-2, giant 1 (2 in a relic heart).
- Flora: 3 species per station, 8-20 clumps.

## 5. Spawning

- Each individual gets a home area that is one of its species' homes; spots are rejection-sampled with
  `sg.free(L, x, z, r)` and `sg.off_paths` (alien chambers) so nothing sits on a doorway route or a stall spot.
- Flyers and giants have a height band (gulls 2-5 m, ray 8-16 m, eel on shaft walls); they do not collide with the floor
  solids, only the area box.
- Relics: spawn inside room boxes (world space from the ruin grid and origin) at least 1.5x the creature radius from walls.

## 6. Behaviour model

State per creature (plain data): `{ id, sp, pos = {x, y, z}, yaw, home, mode, t, goal, seen }`. Modes:
`idle`, `wander`, `approach`, `follow`, `circle`, `perch`, `flee`, `hide`, `block`, `snatch`, `swarm`, `sleep`.

- **Sense:** distance to the nearest player in the same station (squared, integers where possible); curious notice at
  `notice` m, shy at `fear` m; sprinting doubles the fear range.
- **Curious:** approach to `keep` m, then follow / circle / perch by quirk; loses interest after `bored` s (cooldown).
- **Shy:** flee along the nav graph to the node farthest from the player within 3 hops, then `hide` (dimmed, tucked)
  until the player is beyond 1.5x fear for 4 s.
- **Annoyances:**
  - nudge: when touching, push the body 0.3-0.6 m (scaled by species mass), only to a spot `sg.free` accepts; cooldown
    6 s; never while a panel is open or during the pickpocket chase.
  - block: a blocker parks in a doorway box on your route for 6-12 s; walking into it for 1.5 s or Use shoos it; never the
    same doorway twice in 90 s; never in a hangar mouth or the bay door; never while you are chasing the thief.
  - snatch: a glint pip next to you lifts min(5, credits) credits ("A glint pip snatched 3 c!"), hops off at 1.2x walk;
    catch it (1.3 m) or wait 20 s and it drops them where it stands, a glint you walk over; leaving the station refunds
    anything still carried or dropped. Never takes items, the coin or banked loot.
  - swarm: orbit the head at 1.2 m, a light screen-edge flicker; scatter when sprinting or Use.
- **Use** near a curious creature: pet it (a line, a chirp; no stats). Shy ones cannot be caught.
- Creatures ignore each other except that shy species also flee giants (a little life between them).
- The pickpocket, stalls and the bar keep priority: creatures never stand on a stall or bar spot.

## 7. Movement and pathing

- On foot: the station's nav graph (`sg.build_nav`, `sg.route`, `sg.clear`) as the pickpocket uses; paths cached per
  creature, recomputed at most once per second; ground creatures collide with walls and solids like the body (radius by
  size); giants and flyers move in their area box and height band.
- Relics: room-graph hops through doors (ruin doors), straight lines inside a room; swimmers keep 1x radius off walls.
- Speeds are multiples of the walking speed (tiny 0.6, small 1.1-1.3, medium 0.9, big 0.4, giant 0.25 m/s-scaled).

## 8. Collision and pushing

- The player is never stopped for more than 12 s and never boxed in: blockers yield; other creatures are soft (they push
  out of the body; the body is not pushed except by a nudge).
- Relic: a giant is a soft sphere for the Villa: overlap adds a small velocity away (no hull damage, no Charge cost).

## 9. Determinism, saves, co-op

- 10 Hz AI, staggered by id (`(tick + id) % 6 == 0`), movement every tick from the AI goal; only `saucer.math`,
  per-creature rng from child seeds, sorted iteration.
- `state.fauna[key]` (key `"st:<seed>"` / `"relic:<sector>:<site>"`) holds plain data: saved, snapshotted and hashed with
  the state. Created lazily when the first player enters, removed when the last leaves (pending snatches refunded first).
  Nil until then: the seed-42 replays (no station walk, no relic flight) keep their hashes. VERSION stays 27.
- Co-op: one shared herd per station; each creature reacts to the nearest player there, so every player sees the same
  creatures (lockstep inputs-only netplay keeps it in sync). Guests may pet; credits are per player.

## 10. Rendering at 480 x 270

- Procedural low-poly bodies from `saucer.mesh.build`, built once per species and family tint (small <= 200 tris,
  medium <= 600, giants <= 2500), animated with yaw/pitch/scale offsets from the tick (bob, hop, flap, undulate).
- Small creatures get a bright accent (eyes, glow) so they read at 480x270; tiny swarms are sprites.
- Distance culling: tiny/small 30 m, medium 60 m, big 120 m, giants always while their area/room is visible.
- Caps: <= 80 fauna draws and <= 60 flora draws per viewport; flora clumps share instanced meshes.

## 11. Budgets

- Sim: <= 0.15 ms per tick for a 30-creature herd (checked as work counters: AI updates per tick <= 6, path searches per
  second <= 4).
- Memory: herd state < 8 KB serialized per station.

## 12. Tests and coverage

- `tests/lua/fauna_spec.lua`: catalog sanity; rosters over 64 seeds and every family (>= 5 species, guarantees);
  determinism; spawn spots free and inside their areas; AI determinism (two runs, same hash); curious approach, shy flee,
  follow, circle, perch, swarm; nudge bounds; block timeout and shoo; snatch catch, drop and refund; no hostility (no
  credits lost after leaving, no damage fields touched); lazy herd and removal; save round trip; co-op shared herd.
- `tests/lua/fauna_view_spec.lua`: bodies for every species, draw caps, culling (fake view).
- `tests/game/fauna.lua`: walk a station, meet each roster species; `--restore-every-tick` variant.
- Gate: `openspec validate --all --strict`; Lua >= 95 % from unit specs, C >= 95 %; full ctest with seed-42 replays.

## 13. Later: planet flora and fauna (outlook, not built)

- Biomes from the planet's aspect (Ember, Verdant, Tide, Frost, ...): grazing herds near cities, sky jellies, burrowers.
- Same catalog format with `homes = { "surface:<biome>", "city:<ring>" }`, same temperaments and quirks.
- Surface herds render as impostors beyond 200 m; the existing rare pet critter stays a separate system.
- City fauna: pigeons-of-the-stars on plazas, a giant that walks the city ring once a day.

## 14. Phases (each committed and pushed before the next)

| Phase | Content |
|---|---|
| F0 | this plan |
| F1 | catalog, rosters, spawning, `fauna_spec` part 1 |
| F2 | on-foot AI and annoyances in trader stations, wiring into `visit.step`, co-op and saves |
| F3 | station view: bodies, flora, swarms; screenshots |
| F4 | relic stations: rosters, flying AI, soft push, view |
| F5 | budgets, pockets, ROADMAP, full gate |

## 15. Defaults Steve may want to change

- 5 species per station (6 with a big alien wing); flora on top.
- The snatcher takes credits only and always gives them back.
- Blockers hold a doorway for at most 12 s.
- Creatures cannot be hurt, caught (except the snatcher) or taken home; no link to pets yet.
- Herds reset when everyone leaves a station (positions are not remembered between visits).

## 16. Status (2026-12-11, 02:00 Europe/Warsaw)

- F0 plan, F1 catalog/rosters/spawning, F2 on-foot herd AI, F3 station view: done, with `fauna_spec`, `faunaai_spec`,
  `fauna_view_spec`. Station screenshots in `/workspace/saucer/fauna_shots/` (box only).
- F4 part 1 done: relic rosters and render-only creatures that react to the eye (`view/relicfauna.lua`,
  `relicfauna_spec`). Open: soft push on the Villa, a leviathan lying across a hall door, dome limpets riding the dome
  (sim work, 4.3), a relic game test, relic screenshots (the shot script's free camera did not take at the helm).
- Open from F2: `tests/game/fauna.lua`. (Fixed: leaving by the docked bay door now also refunds and drops the herd.) Was: a
  herd may linger in `state.fauna` until the next station visit of that seed (credits are still refunded only via
  `board`); creature tint by builder civ in relics (families only for now).
