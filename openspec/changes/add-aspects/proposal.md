## Why

Phase 2 of the endless plane ("Aspects"): the nine compass aspects of Phase 0 so far only name and colour a system on
the map. Make them show in play: a plane system's aspect drives its star, setting, palette, sky, music and a mild
hazard (heat, cold, gravity), so each direction of the plane feels different.

## What Changes

- **Look**: each aspect row in `data/base/galaxy/plane.lua` gains a sky tint, a world colour, an optional air colour,
  a sky going-on (`aura`) and a music mood. `sim/settings.lua` takes a plane system's setting and star from its stub
  and tints worlds, bands, lanes, coma, disk, rocks, star and air by the aspect, more the purer and further out
  (`M.tint`). `view/settings.lua` draws the going-on (Ember flare, Stone dust lane, Weight lens ring, Hush lights
  going out, Frost aurora, Prism sweeping beams, Abstract turning lattice, Tide storm bands, Verdant drifting pods);
  `view/render.lua` tints the nebulae; `view/materials.lua` changes the sky metal reflects (sun strength, ambient,
  band); `view/music.lua` plays the aspect's mood in open space.
- **Hazards** (`sim/aspects.lua`, new; mild, on by default via `hazards = true`): strength = look strength x ring / 4
  (halved in a Veil). Heat: Charge regenerates up to 30% faster, shields up to 35% slower. Cold: Charge and shields up
  to 40% slower. Gravity: flying in open space drains up to 0.6 Charge a second and a body city's pull grows up to 3x.
  The other six aspect hazards come in later phases. Danger stays capped at 3. The arrival message and the systems
  panel say which hazard is on.
- **Plane stubs** keep the aspect their star and setting were drawn from (`flavour`); the stub hash and known-answer
  vectors are unchanged.
- **Map polish**: panel title "SYSTEMS", the "Here" line fits one line (Fold Core cost moved to the row hint), the
  reach ring is drawn with 2 px dots, system dots are larger.
- **Unchanged**: Home, the 7 legacy sectors and the near-Home commons have no aspect, so the state hash and the seed-42
  replays are unchanged (slice `396b6688c845bafb`, co-op `7f8350c57eb5b2fa`); nothing is added to the state.

## Impact

- Specs: `endless-plane` (ADDED)
- Code: `sim/aspects.lua` (new), `sim/plane.lua`, `sim/galaxy.lua`, `sim/settings.lua`, `sim/game.lua`, `sim/hull.lua`,
  `sim/cities.lua`, `view/settings.lua`, `view/render.lua`, `view/music.lua`, `view/materials.lua`, `view/map.lua`,
  `data/base/galaxy/plane.lua`
- Tests: `tests/lua/aspects_spec.lua` (new), `settings_spec`, `planegame_spec`, `widerdark_spec`; tool `tools/shots/aspects.lua`
