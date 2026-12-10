-- SPDX-License-Identifier: MIT
-- add-wonders-coop: the co-op roles (sim/crew.lua)
return {
  resolve = 25,             -- ly past the party's sight a Navigator's resolve brings onto the map
  resolve_seconds = 20,     -- how long a resolve takes at the Observatory
  tune_seconds = 15,        -- how long tuning the Fold Core takes
  tune_discount = 0.1,      -- the tuned jump's Charge discount
  max_hops = 24,            -- a plotted route's longest
  file_credits = 12,        -- per survey report the Archivist files
  log_credits = 25,         -- per going-on the Lookout logs
  regrow_seconds = 150,     -- co-op: the Drift Gleaning regrows one find this often
  glean_max = 3,
}
