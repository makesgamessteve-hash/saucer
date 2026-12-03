## Why

Steve: "It seems like all stations are in the same place. Please make it so that they are in different interesting
places (orbiting a moon or planet, inside an asteroid belt, at the border of a ring surrounding a planet like Saturn,
please invent ten more potential places); folding space should bring the saucer to new interesting planets and star
systems." Every trader station sat in the same empty space, under the same sky billboards (one ringed giant in every
sector) and one of five near-identical suns. He also reported that "when leaving the saucer in the station there are
parts of the frame that stay in the way of the player".

## What Changes

- **Station settings** (`sim/settings.lua`, new): fourteen settings, a seeded shuffle per universe so neighbouring
  sectors differ: orbiting a moon, orbiting a planet, inside an asteroid belt, at the edge of a ringed giant's rings,
  a gas giant's Trojan cluster, the gap of a double-ringed world, skimming a hot Jupiter, a binary pair of planets, a
  tidally locked world's terminator, a comet's coma, a nebula's dusty lane, a planet-moon Lagrange point, a rogue
  planet far from any star, and a young star's debris disk. Each lays its worlds out round the station's existing
  dock anchor, in the direction you see the station from the arrival point. Pure and never saved.
- **Stars** (`view/lights.lua`): a far sector's star comes from its setting (yellow, white, orange and red dwarfs, a
  blue giant, a red giant, a white dwarf, a young star, a binary star, or none): colour, brightness, glow size and
  direction differ fold to fold. The home sector keeps its old star.
- **Drawing** (`view/settings.lua`, new): band-shaded sky globes lit toward the star (day side, terminator, night
  side), two-half rings, belt bands, a debris disk, a comet's nucleus, coma and tail, nebula lane walls, setting fog,
  and real world-space rock fields round the station (shaded toward the star, culled by distance, faded when you fly
  into one). The fixed ringed-giant billboard is gone; a far sector turns the remaining nebulae by its bearing; a rogue
  planet's sky has no nebula glow.
- **Leaving the docked Villa** (`view/render.lua`, `meshes/saucer.lua`, `sim/stationhull.lua`): from outside the hull
  only the dome deck's rooms are drawn (lower-deck rooms poked through the belly as white slivers); no hull seam crosses
  the doorway (one ran down the middle of the way out as a dark pole); bay crane hooks keep off the pad and the way to
  the back door.
- Nothing in the state changes: VERSION stays 26, the seed-42 replays keep their hashes, the home sector is unchanged.

## Impact

- Specs: `station-settings` (ADDED)
- Code: `sim/settings.lua`, `view/settings.lua`, `view/lights.lua`, `view/render.lua`, `meshes/saucer.lua`,
  `sim/stationhull.lua`; tests `tests/lua/settings_spec.lua`; shot tour `tools/shots/settings.lua`
