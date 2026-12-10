-- SPDX-License-Identifier: MIT
-- add-havens-debt: the retreat trap the bots found (b05b: seed 2026, --hardcore). A broke pilot on a Tier-1 Fold Core
-- in a danger-2 system retreats again and again. Before Phase 5 each tow (up to 4 x 80) came out of Charge, which only
-- regenerates in open space, so the saucer could neither jump nor earn. Now each tow folds you to the nearest Haven,
-- the unpaid bill is debt, the Charge never drops under one T1 jump and the system's Drift Gleaning is free salvage.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local haven = require("sim.haven")
local get = function() return T.state().players[1] end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local st = T.state()
T.assert(st.hardcore, "hardcore is on")
local trap
for _, s in ipairs(galaxy.reach(st.seed, 1, 60)) do
  if s.plane and s.danger >= 2 and not s.haven then trap = s break end
end
T.assert(trap ~= nil, "a danger-2 system near Home")
for k = 1, 4 do
  st = T.state()
  if st.sector_id ~= trap.id then game.enter_sector(st, trap.id) end
  local p = get()
  p.credits, p.ship.charge, p.site = 0, 5, 0
  p.ship.hull = 0
  T.wait(2)
  st = T.state()
  p = get()
  print(string.format("TRAP retreat %d: in %s (haven %s), charge %d, debt %d, credits %d", k,
    galaxy.sector(st.seed, st.sector_id).name, tostring(haven.is_haven(st.seed, st.sector_id)), p.ship.charge // 1,
    p.debt or 0, p.credits or 0))
  T.assert(haven.is_haven(st.seed, st.sector_id), "towed to a Haven")
  T.assert(p.ship.charge >= haven.reserve(), "the limp reserve holds")
end
local p = get()
T.assert((p.debt or 0) > 0, "the unpaid bills are tow debt")
T.assert(galaxy.ready(T.state(), p), "ready to fold out again")
print("TRAP escaped")
