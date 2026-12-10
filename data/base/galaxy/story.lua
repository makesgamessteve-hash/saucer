-- SPDX-License-Identifier: MIT
-- Story and pull (endless plane Phase 4, OpenSpec add-story-pull): where the mystery's clue cells lie on the plane,
-- the beacon cone that points at the next one, the signal badge, the pacing director and the atlas pages.
-- Mods may override this file.
return {
  heart_ring = 5,           -- the Heart lies in this ring (ring 5: 200 to 288 ly, about 3 to 5 hours of play)
  clue2 = { 8, 34 },        -- ly from Home for the Witness Echo (rings 1 to 2), at most 2 Tier-1 jumps away
  clue2_hops = 2,
  clue3_rings = { 3, 4 },   -- the Heart Key's rings (72 to 200 ly)
  bearing_half = 20,        -- degrees either side of the story's bearing the clue 2 and Heart cells are drawn from
  wedge = 40,               -- clue 3 lies within one aspect wedge (degrees) of that bearing
  cone = 20,                -- half width of the beacon cone on the map (degrees)
  cone_jitter = 8,          -- the cone's centre sits up to this many degrees off the target's true bearing
  signal = { 100, 50, 25, 10 }, -- ly to the target for signal 2, 3, 4 and 5 (1 beyond); 0 outside the cone
  quiet = { 10, 15 },       -- pacing director: quiet minutes before a signal fragment, then a trader tip
  survey = 12,              -- visited systems in a civ's zones for a 100% atlas page
  log = 64,                 -- discoveries the atlas log keeps (the oldest drop off)
}
