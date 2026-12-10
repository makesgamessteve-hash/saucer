-- SPDX-License-Identifier: MIT
-- Aspects in play (OpenSpec add-aspects, Phase 2 of the endless plane). A plane system's flavour aspect (the one
-- sim/plane.lua drew its star and setting from) gives it a look (sky tint, world colours, air, a moving sky
-- going-on, a music mood) and, where the plane's tuning turns hazards on, a mild hazard: heat, cold or gravity.
-- Pure functions of the universe seed and the system id; nothing is stored. Home, the legacy sectors and the
-- commons near Home have no aspect, so they look, sound and play exactly as before.
local plane = require("sim.plane")
local M = {}

M.ACTIVE = { heat = true, cold = true, gravity = true } -- the other six hazards come with later phases

local function clamp(x, a, b) return x < a and a or (x > b and b or x) end

-- of(seed, sid) -> nil (no aspect) or { index, id, name, row, s (look strength 0..1), purity, ring, tier, veil,
--   hazard (kind or nil), k (hazard strength 0..1) }
function M.of(seed, sid)
  local g = sid and require("sim.galaxy").sector(seed, sid)
  if not g or not g.plane or not g.flavour then return nil end
  local T = plane.tune()
  local row = T.aspects[g.flavour]
  local hz = T.hazards and M.ACTIVE[row.hazard] and row.hazard or nil
  local k = 0
  if hz then
    k = clamp(g.strength * g.ring / (T.hazard_full_ring or 4), 0, 1) * (g.veil and 0.5 or 1)
    if k <= 0 then hz = nil end
  end
  return { index = g.flavour, id = row.id, name = row.name, row = row, s = g.strength, purity = g.purity,
           ring = g.ring, tier = g.tier, veil = g.veil, hazard = hz, k = k }
end

-- hazard(seed, sid) -> nil or { kind, k, charge, shield, drain, city, label }: the factors the sim applies
-- (charge and shield multiply regeneration, drain is Charge a second while flying in open space, city multiplies a
-- body city's pull)
function M.hazard(seed, sid)
  local a = M.of(seed, sid)
  if not a or not a.hazard then return nil end
  local h = plane.tune().hazard[a.hazard]
  local k = a.k
  return { kind = a.hazard, k = k, aspect = a.name, charge = 1 + k * (h.charge or 0), shield = 1 + k * (h.shield or 0),
           drain = k * (h.drain or 0), city = 1 + k * (h.city or 0), label = h.label }
end

-- the hazard line for the map and the arrival message ("Ember heat 40%: shields recharge slower, Charge surges")
function M.describe(hz)
  if not hz then return nil end
  return string.format("%s %d%%: %s", hz.aspect, math.floor(hz.k * 100 + 0.5), hz.label)
end

-- mix(c, tint, t) -> c blended toward tint by t (colours are { r, g, b [, a] })
function M.mix(c, tint, t)
  if not c then return nil end
  return { c[1] + (tint[1] - c[1]) * t, c[2] + (tint[2] - c[2]) * t, c[3] + (tint[3] - c[3]) * t, c[4] }
end

return M
