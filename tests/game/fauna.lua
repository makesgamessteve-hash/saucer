-- SPDX-License-Identifier: MIT
-- add-station-fauna F2: a station's herd on foot. The herd appears when the player stands in the station, has at
-- least five species with a curious and a shy one, moves on its own, never harms the player, and any snatched credits
-- come back when the player leaves.
local T = saucer.test
local visit = require("sim.visit")
local ai = require("sim.faunaai")
local fauna = require("sim.fauna")

T.wait(5)
local st = T.state()
local p = st.players[1]
p.mode, p.panel, p.site = "helm", false, 0
local tp = st.sector.trader.pos
p.ship.pos = { tp[1] + 60, tp[2], tp[3] + 60 }
local ctx = { msg = function() end, fx = function() end }
T.assert(visit.pocket(st, p, visit.pocket_size(), ctx), "into the station pocket")
p.ship.morph, p.ship.t_left = false, 0
T.wait(60)
local h = ai.herd(st, p)
T.assert(h ~= nil and #h.herd > 0, "the station's herd is out")
local species, cur, shy = {}, false, false
for _, c in ipairs(h.herd) do
  local sp = fauna.species(c.sp)
  if not species[c.sp] then species[c.sp] = true; species[#species + 1] = c.sp end
  cur = cur or sp.temper == "curious"
  shy = shy or sp.temper == "shy"
  T.assert(sp.temper ~= "hostile", "nothing is hostile")
end
T.assert(#species >= 5 and cur and shy, "five species or more, curious and shy")
local before = {}
for k, c in ipairs(h.herd) do before[k] = { c.pos[1], c.pos[3] } end
T.wait(600)
-- re-read the state: under --restore-every-tick the old tables are stale copies
st = T.state()
p = st.players[1]
h = ai.herd(st, p)
T.assert(h ~= nil and #h.herd > 0, "the herd is still out")
local moved = 0
for k, c in ipairs(h.herd) do
  if before[k] and (math.abs(c.pos[1] - before[k][1]) + math.abs(c.pos[3] - before[k][2])) > 0.05 then moved = moved + 1 end
end
T.assert(moved > 0, "the creatures move on their own")
-- whatever a pip carries comes back when the player leaves, and the herd is dropped
local credits = p.credits or 0
h.herd[1].carry = { by = p.index, n = 3 }
local key = ai.key(p)
T.assert(ai.leave(st, p, key, ctx) == 3, "the snatched credits come back")
T.assert((p.credits or 0) == credits + 3, "no credits lost for good")
T.assert(st.fauna == nil or st.fauna[key] == nil, "the herd is dropped when the last player leaves")
saucer.log.info("fauna ok: " .. #species .. " species, " .. moved .. " moving")
