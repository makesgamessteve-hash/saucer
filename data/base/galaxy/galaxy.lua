-- SPDX-License-Identifier: MIT
-- The galaxy and the Fold Core (concept §3.4, §5.1, OpenSpec add-wider-dark).
-- Mods may override this file.
return {
  sectors = 7,              -- including home; the far end of the spine is the Heart sector
  spine = 4,                -- home -> 2 -> 3 -> Heart: the mystery follows this chain
  hop = { 8, 12 },          -- map distance between linked sectors (light years)
  civs_per_sector = { 2, 3 },
  names = { "Drift", "Reach", "Shoal", "Verge", "Hollow", "Tangle", "Lantern", "Weir", "Cinder", "Brink", "Still" },
  prefixes = { "Amber", "Quiet", "Low", "Pale", "Far", "Glass", "Iron", "Salt", "Hush", "Ember" },
  -- Fold Core tiers: how far one jump reaches on the plane (light years; endless plane Phase 1), its Charge cost,
  -- and the legacy number of links (the old 7-sector graph, kept for galaxy.hops)
  core = {
    { reach = 18, hops = 1, charge = 40 },
    { reach = 30, hops = 2, charge = 32, price = 450, rep = 1 },
    { reach = 45, hops = 3, charge = 25, price = 900, rep = 2 },
    -- add-havens-debt (Phase 5): T4 to T6 each need an aspect part from a wonder (a lens from ring 3-4, a keel from
    -- ring 5-6, a knot from ring 7 and out), used up by the upgrade
    { reach = 65, hops = 3, charge = 26, price = 1400, rep = 2, part = "lens" },
    { reach = 95, hops = 3, charge = 24, price = 2000, rep = 2, part = "keel" },
    { reach = 140, hops = 3, charge = 22, price = 2800, rep = 2, part = "knot" },
  },
  relay_discount = 0.4,     -- add-havens-debt: a lit Relay beacon at either end of a jump cuts its Charge by 40%
  glean = { 60, 120 },      -- add-havens-debt: a Drift Gleaning is worth this many credits x (1 + 0.25 x tier)
  debt_bills = 3,           -- add-havens-debt: tow debt blocks Fold Core upgrades once past this many top bills
  spool = 3.0,              -- seconds from the last yes to the jump
  arrival_spacing = 40,     -- meters between saucers arriving in formation
}
